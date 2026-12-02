import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/application/traffic/traffic_capture.dart';
import 'package:req_vex/application/traffic/traffic_services.dart';
import 'package:req_vex/data/traffic/captured_request_json.dart';
import 'package:req_vex/domain/traffic/captured_request.dart';
import 'package:req_vex/domain/traffic/network_connection.dart';
import 'package:req_vex/domain/traffic/traffic_filter.dart';
import 'package:req_vex/presentation/controls/vex_button.dart';
import 'package:req_vex/presentation/traffic/traffic_panel.dart';
import 'package:req_vex/presentation/traffic/traffic_view_model.dart';

void main() {
  testWidgets('selecting a request opens its details beside the table', (
    tester,
  ) async {
    final capture = _FakeCapture();
    final model = TrafficViewModel(_services(capture));
    await model.start();
    capture.session.emit(
      const RequestCaptured(
        CapturedRequest(
          id: 'one',
          method: 'GET',
          url: 'http://example.test/',
          protocol: 'HTTP/1.1',
          statusCode: 200,
        ),
      ),
    );
    await tester.pump();

    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: TrafficPanel(model: model),
      ),
    );
    await tester.tap(find.text('Unknown'));
    await tester.pump();
    expect(find.text('Unknown'), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('Unknown').last).dx, greaterThan(400));
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is VexButton && w.label == 'Close request details',
      ),
    );
    await tester.pump();
    expect(find.text('Unknown'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    model.dispose();
  });

  test('capture events drive status and keep the latest requests', () async {
    final capture = _FakeCapture();
    final model = TrafficViewModel(_services(capture));
    await model.start();
    expect(model.capturing, isTrue);
    expect(model.busy, isTrue);

    capture.session.emit(const CaptureReady());
    for (var i = 0; i <= TrafficViewModel.maxRequests; i++) {
      capture.session.emit(RequestCaptured(CapturedRequest(id: '$i')));
    }
    capture.session.emit(const CaptureEnded(exitCode: 2, diagnostic: 'boom'));
    await pumpEventQueue();

    expect(model.busy, isFalse);
    expect(model.capturing, isFalse);
    expect(model.status, 'Capture failed (2). boom');
    expect(model.totalCount, TrafficViewModel.maxRequests);
    expect(model.visibleRequests.first.id, '1');
    model.dispose();
  });

  test('requests are attributed to the process that owns the socket', () {
    const request = CapturedRequest(
      id: 'a',
      clientAddress: '127.0.0.1',
      clientPort: 5000,
    );
    const owner = NetworkConnection(
      app: 'curl',
      pid: 7,
      protocol: 'TCP',
      local: '127.0.0.1:5000',
      remote: '1.1.1.1:443',
    );
    expect(request.findOwner([owner]), same(owner));
    expect(request.withOwner(owner).app, 'curl');
  });

  test('decodes capture records and filters them', () {
    final request = decodeCapturedRequest({
      'id': 'x',
      'method': 'POST',
      'scheme': 'https',
      'protocol': 'HTTP/2.0',
      'code': 404,
      'mime': 'application/problem+json; charset=utf-8',
      'port': 5123,
      'duration': 12,
      'size': 30,
    });
    expect(request.statusCode, 404);
    expect(request.clientPort, 5123);
    expect(request.durationMs, 12);
    expect(TrafficFilter.values.where((filter) => filter.matches(request)), [
      TrafficFilter.all,
      TrafficFilter.https,
      TrafficFilter.http2,
      TrafficFilter.json,
      TrafficFilter.clientError,
    ]);
    expect(() => decodeCapturedRequest({}), throwsFormatException);
  });
}

TrafficServices _services(_FakeCapture capture) => TrafficServices(
  capture: capture,
  connections: const _NoConnections(),
  icons: const _NoIcons(),
  files: const _NoFiles(),
);

class _FakeCapture implements TrafficCapture {
  final session = _FakeSession();

  @override
  Future<CaptureSession> start() async => session;
}

class _FakeSession implements CaptureSession {
  final _events = StreamController<CaptureEvent>();

  void emit(CaptureEvent event) => _events.add(event);

  @override
  String get certificatePath => 'ca.cer';

  @override
  Stream<CaptureEvent> get events => _events.stream;

  @override
  Future<void> stop() async {
    _events.add(const CaptureEnded(exitCode: 0));
    await _events.close();
  }
}

class _NoConnections implements ConnectionMonitor {
  const _NoConnections();

  @override
  Future<List<NetworkConnection>> read() async => const [];
}

class _NoIcons implements AppIconSource {
  const _NoIcons();

  @override
  Future<Map<String, Uint8List?>> load(Map<int, String> applications) async =>
      const {};
}

class _NoFiles implements FileOpener {
  const _NoFiles();

  @override
  Future<void> open(String path) async {}
}
