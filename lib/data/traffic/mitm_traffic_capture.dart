import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import '../../application/traffic/traffic_capture.dart';
import '../desktop_workspace_file.dart';
import 'captured_request_json.dart';

/// Runs the bundled mitmdump in local capture mode with `capture.py`.
class MitmTrafficCapture implements TrafficCapture {
  const MitmTrafficCapture();

  /// How long [CaptureSession.stop] waits before killing the engine.
  static const stopTimeout = Duration(seconds: 5);

  @override
  Future<CaptureSession> start() async {
    final engine = _engineDirectory();
    final config = Directory('${(await desktopDataDirectory()).path}/capture');
    await config.create(recursive: true);
    final process = await Process.start(
      Platform.isWindows
          ? '$engine/mitmdump.exe'
          : '$engine/mitmproxy.app/Contents/MacOS/mitmdump',
      [
        '-q',
        '--mode',
        'local',
        '--set',
        'confdir=${config.path}',
        '-s',
        '$engine/capture.py',
      ],
    );
    return _MitmCaptureSession(
      process,
      certificatePath: '${config.path}/mitmproxy-ca-cert.cer',
    );
  }

  static String _engineDirectory() {
    final location = File(Platform.resolvedExecutable).parent;
    if (Platform.isWindows) return '${location.path}/capture';
    final arch = Abi.current() == Abi.macosArm64 ? 'arm64' : 'x86_64';
    return '${location.parent.path}/Helpers/capture-$arch';
  }
}

class _MitmCaptureSession implements CaptureSession {
  _MitmCaptureSession(this._process, {required this.certificatePath}) {
    _stdoutDone = _lines(_process.stdout).listen(_onOutput).asFuture<void>();
    _stderrDone = _lines(_process.stderr).listen((line) {
      if (line.trim().isNotEmpty) _diagnostic = line;
    }).asFuture<void>();
    unawaited(_finish());
  }

  static const _ready = 'RVX_READY';
  static const _recordPrefix = 'RVX ';

  final Process _process;
  final _events = StreamController<CaptureEvent>();
  late final Future<void> _stdoutDone;
  late final Future<void> _stderrDone;
  String _diagnostic = '';
  Future<void>? _stopping;

  @override
  final String certificatePath;

  @override
  Stream<CaptureEvent> get events => _events.stream;

  static Stream<String> _lines(Stream<List<int>> bytes) => bytes
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());

  void _onOutput(String line) {
    if (line == _ready) {
      _events.add(const CaptureReady());
    } else if (line.startsWith(_recordPrefix)) {
      try {
        final json = jsonDecode(line.substring(_recordPrefix.length));
        _events.add(
          RequestCaptured(decodeCapturedRequest(json as Map<String, Object?>)),
        );
      } on Object {
        _diagnostic = line;
      }
    } else if (line.trim().isNotEmpty) {
      _diagnostic = line;
    }
  }

  Future<void> _finish() async {
    final exitCode = await _process.exitCode;
    try {
      await Future.wait([_stdoutDone, _stderrDone]);
    } on Object {
      // Output errors only affect the diagnostic text.
    }
    _events.add(CaptureEnded(exitCode: exitCode, diagnostic: _diagnostic));
    await _events.close();
  }

  @override
  Future<void> stop() => _stopping ??= _stop();

  Future<void> _stop() async {
    try {
      // capture.py shuts mitmproxy down when its stdin closes.
      await _process.stdin.close();
    } on Object {
      // The engine already exited.
    }
    await _process.exitCode.timeout(
      MitmTrafficCapture.stopTimeout,
      onTimeout: () {
        _process.kill();
        return _process.exitCode;
      },
    );
  }
}
