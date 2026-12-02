import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../application/traffic/traffic_capture.dart';
import '../../application/traffic/traffic_services.dart';
import '../../domain/traffic/captured_request.dart';
import '../../domain/traffic/network_connection.dart';
import '../../domain/traffic/traffic_filter.dart';

class TrafficViewModel extends ChangeNotifier {
  TrafficViewModel(this._services);

  static const maxRequests = 1000;
  static const ownerRefresh = Duration(seconds: 3);

  final TrafficServices _services;
  final _requests = <String, CapturedRequest>{};
  final _icons = <String, Uint8List?>{};
  final search = TextEditingController();
  List<NetworkConnection> _connections = const [];
  CaptureSession? _session;
  StreamSubscription<CaptureEvent>? _events;
  Timer? _ownerTimer;
  String? _certificatePath;
  String _status = 'Capture HTTP requests from local applications';
  bool _busy = false;
  bool _failed = false;
  bool _disposed = false;
  TrafficFilter _filter = TrafficFilter.all;
  String? _selectedId;
  bool _searching = false;

  bool get capturing => _session != null;
  bool get busy => _busy;

  /// Whether the last capture could not start or exited with an error.
  bool get failed => _failed;
  String get status => _status;
  String? get certificatePath => _certificatePath;
  TrafficFilter get filter => _filter;
  bool get searching => _searching;
  int get totalCount => _requests.length;
  CapturedRequest? get selected => _requests[_selectedId];
  String? get selectedId => _selectedId;

  List<CapturedRequest> get visibleRequests {
    final query = search.text.trim().toLowerCase();
    return _requests.values
        .where(
          (request) => _filter.matches(request) && request.matchesQuery(query),
        )
        .toList();
  }

  Uint8List? iconFor(String app) => _icons[app];

  Future<void> start() async {
    if (_busy || _session != null) return;
    _busy = true;
    _failed = false;
    _status = 'Starting capture…';
    notifyListeners();
    final CaptureSession session;
    try {
      session = await _services.capture.start();
    } on Object catch (error) {
      if (_disposed) return;
      _busy = false;
      _failed = true;
      _status = 'Could not start capture: $error';
      notifyListeners();
      return;
    }
    if (_disposed) {
      unawaited(session.stop());
      return;
    }
    _session = session;
    _certificatePath = session.certificatePath;
    _events = session.events.listen(_onEvent);
    unawaited(_refreshOwners(session));
    notifyListeners();
  }

  Future<void> stop() async {
    final session = _session;
    if (session == null) return;
    _busy = true;
    _status = 'Stopping capture…';
    notifyListeners();
    await session.stop();
  }

  Future<void> openCertificate() async {
    final path = _certificatePath;
    if (path == null) return;
    try {
      await _services.files.open(path);
    } on FileOpenFailure catch (failure) {
      if (_disposed) return;
      _status = failure.message;
      notifyListeners();
    }
  }

  void selectFilter(TrafficFilter filter) {
    _filter = filter;
    _selectedId = null;
    notifyListeners();
  }

  void select(String? id) {
    _selectedId = id;
    notifyListeners();
  }

  void toggleSearch() {
    _searching = !_searching;
    if (!_searching) search.clear();
    notifyListeners();
  }

  void searchChanged() => notifyListeners();

  void _onEvent(CaptureEvent event) {
    if (_disposed) return;
    switch (event) {
      case CaptureReady():
        _status = 'Capturing local HTTP traffic';
        _busy = false;
      case RequestCaptured(:final request):
        final owner =
            _requests[request.id]?.owner ?? request.findOwner(_connections);
        _requests[request.id] = request.withOwner(owner);
        if (_requests.length > maxRequests) {
          _requests.remove(_requests.keys.first);
        }
      case CaptureEnded(:final exitCode, :final diagnostic):
        _ownerTimer?.cancel();
        _session = null;
        _events = null;
        _busy = false;
        _failed = exitCode != 0;
        _status = exitCode == 0
            ? 'Capture stopped'
            : 'Capture failed ($exitCode). $diagnostic';
    }
    notifyListeners();
  }

  Future<void> _refreshOwners(CaptureSession session) async {
    bool current() => !_disposed && _session == session;
    try {
      final connections = await _services.connections.read();
      if (!current()) return;
      _connections = connections;
      for (final MapEntry(key: id, value: request)
          in _requests.entries.toList()) {
        if (request.owner == null) {
          _requests[id] = request.withOwner(request.findOwner(connections));
        }
      }
      await _loadIcons(connections);
      if (current()) notifyListeners();
    } on Object {
      // Process attribution is best effort.
    }
    if (current()) {
      _ownerTimer = Timer(
        ownerRefresh,
        () => unawaited(_refreshOwners(session)),
      );
    }
  }

  Future<void> _loadIcons(List<NetworkConnection> connections) async {
    final pending = <int, String>{};
    final seen = _icons.keys.toSet();
    for (final connection in connections) {
      if (connection.pid > 0 && seen.add(connection.app)) {
        pending[connection.pid] = connection.app;
      }
    }
    if (pending.isNotEmpty) _icons.addAll(await _services.icons.load(pending));
  }

  @override
  void dispose() {
    _disposed = true;
    _ownerTimer?.cancel();
    unawaited(_events?.cancel());
    final session = _session;
    if (session != null) unawaited(session.stop());
    search.dispose();
    super.dispose();
  }
}
