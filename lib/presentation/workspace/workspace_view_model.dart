import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../../application/collection_request_context.dart';
import '../../application/curl_request.dart';
import '../../application/request_failure.dart';
import '../../application/request_failure_kind.dart';
import '../../application/request_script.dart';
import '../../application/request_transport.dart';
import '../../application/workspace_repository.dart';
import '../../application/workspace_session.dart';
import '../../application/workspace_snapshot.dart';
import '../../domain/history_entry.dart';
import '../../domain/collection_settings.dart';
import '../../domain/request_collection.dart';
import '../../domain/request_data.dart';
import '../../domain/response_data.dart';
import '../../domain/saved_request.dart';
import 'field_editor.dart';
import 'request_tab.dart';
import 'response_body_format.dart';
import 'workspace_tab.dart';

class WorkspaceViewModel extends ChangeNotifier {
  WorkspaceViewModel(
    this._repository,
    this._transport,
    this._importer,
    this._scriptRunner,
  );

  final WorkspaceRepository _repository;
  final RequestTransport _transport;
  final CollectionImporter _importer;
  final RequestScriptRunner _scriptRunner;
  final _tabs = <WorkspaceTab>[RequestTab(const RequestData())];
  final _expanded = <String>{};
  final search = TextEditingController();
  WorkspaceSession? _session;
  String? _storageError;
  String? _writeError;
  bool _opening = false;
  bool _disposed = false;
  bool _showHistory = false;
  bool _narrowSidebarOpen = false;
  bool _wideSidebarVisible = true;
  bool _responseVisible = true;
  int _active = 0;
  double _split = 0.5;
  double _sidebarWidth = 240;

  List<WorkspaceTab> get tabs => List.unmodifiable(_tabs);
  WorkspaceTab? get activeTab => _tabs.elementAtOrNull(_active);

  WorkspaceSnapshot? get snapshot => _session?.snapshot;
  String? get storageError => _storageError;
  String? get writeError => _writeError;
  bool get showHistory => _showHistory;
  bool sidebarVisible({required bool compact}) =>
      compact ? _narrowSidebarOpen : _wideSidebarVisible;
  bool get responseVisible => _responseVisible;
  double get split => _split;
  double get sidebarWidth => _sidebarWidth;

  String get _query => search.text.trim().toLowerCase();
  bool get isFiltering => _query.isNotEmpty;

  List<HistoryEntry> get filteredHistory {
    final query = _query;
    return (snapshot?.history ?? const <HistoryEntry>[])
        .where(
          (entry) => '${entry.request.method} ${entry.request.url}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
  }

  List<RequestCollection> get filteredCollections =>
      (snapshot?.collections ?? const <RequestCollection>[])
          .where(matchesCollection)
          .toList();

  bool matchesCollectionName(RequestCollection collection) =>
      collection.name.toLowerCase().contains(_query);

  bool matchesCollection(RequestCollection collection) =>
      matchesCollectionName(collection) ||
      matchingRequests(collection).isNotEmpty ||
      collection.folders.any(matchesCollection);

  Iterable<SavedRequest> matchingRequests(
    RequestCollection collection, {
    bool includeAll = false,
  }) {
    final query = _query;
    if (includeAll || matchesCollectionName(collection)) {
      return collection.requests;
    }
    return collection.requests.where(
      (item) =>
          item.name.toLowerCase().contains(query) ||
          item.request.url.toLowerCase().contains(query),
    );
  }

  bool isExpanded(String id) => isFiltering || _expanded.contains(id);

  void filterChanged() => notifyListeners();

  void toggleCollection(String id) {
    if (!_expanded.remove(id)) _expanded.add(id);
    notifyListeners();
  }

  void navigate({required bool history, required bool compact}) {
    if (_showHistory != history) search.clear();
    _showHistory = history;
    if (compact) {
      _narrowSidebarOpen = true;
    } else {
      _wideSidebarVisible = true;
    }
    notifyListeners();
  }

  void dismissSidebar() {
    _narrowSidebarOpen = false;
    notifyListeners();
  }

  Future<void> openStore() async {
    if (_opening || _session != null || _disposed) return;
    _opening = true;
    _storageError = null;
    notifyListeners();
    try {
      final session = await WorkspaceSession.open(_repository);
      if (_disposed) return;
      _session = session;
      _expanded.addAll(session.snapshot.collections.map((item) => item.id));
    } catch (_) {
      _storageError = 'Local storage could not be opened.';
    } finally {
      _opening = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> persist() async {
    try {
      await _session?.persist();
      if (_disposed || _writeError == null) return;
      _writeError = null;
    } catch (_) {
      if (_disposed) return;
      _writeError = 'Workspace changes could not be written to disk.';
    }
    notifyListeners();
  }

  void openRequest(
    RequestData data, {
    SavedRequest? saved,
    String? historyCollectionId,
    bool unsaved = false,
  }) {
    final existing = saved == null
        ? -1
        : _tabs.indexWhere(
            (tab) => tab is RequestTab && tab.savedId == saved.id,
          );
    if (existing >= 0) {
      _active = existing;
    } else {
      _tabs.add(
        RequestTab(
          data,
          savedId: saved?.id,
          name: saved?.name,
          historyCollectionId: historyCollectionId,
        )..dirty = unsaved,
      );
      _active = _tabs.length - 1;
    }
    selectTab(_active);
  }

  void newRequest() => openRequest(const RequestData());

  void openSaved(SavedRequest request) =>
      openRequest(request.request, saved: request);

  void openHistory(HistoryEntry entry) =>
      openRequest(entry.request, historyCollectionId: entry.collectionId);

  void selectTab(int index) {
    _active = index;
    _narrowSidebarOpen = false;
    notifyListeners();
  }

  void openCollectionDetails(String id) {
    final existing = _tabs.indexWhere(
      (tab) => tab is CollectionTab && tab.collection.id == id,
    );
    if (existing >= 0) {
      selectTab(existing);
      return;
    }
    final collection = _session?.collectionPath(id)?.last;
    if (collection == null) return;
    _tabs.add(CollectionTab(collection));
    selectTab(_tabs.length - 1);
  }

  Future<bool> saveCollectionSettings(
    CollectionTab tab,
    String name,
    CollectionSettings settings,
  ) async {
    final session = _session;
    final id = tab.collection.id;
    if (_disposed ||
        !_tabs.contains(tab) ||
        session == null ||
        !session.updateCollectionSettings(id, name, settings)) {
      return false;
    }
    tab.collection = tab.collection.withSettings(name, settings);
    notifyListeners();
    await persist();
    if (_disposed || !_tabs.contains(tab) || _writeError != null) return false;
    if (tab.dirty) {
      tab.dirty = false;
      notifyListeners();
    }
    return true;
  }

  void editCollection(CollectionTab tab) {
    if (tab.dirty) return;
    tab.dirty = true;
    notifyListeners();
  }

  void edit(RequestTab tab) {
    tab.dirty = true;
    if (tab.operation == null) tab.error = null;
    notifyListeners();
  }

  void changeMethod(RequestTab tab, String method) {
    tab.method = method;
    edit(tab);
  }

  void addField(RequestTab tab, List<FieldEditor> fields) {
    if (identical(fields, tab.bodyFields)) {
      tab.bodyFields.add(RequestBodyFieldEditor());
    } else {
      fields.add(FieldEditor.request());
    }
    edit(tab);
  }

  void removeField(
    RequestTab tab,
    List<FieldEditor> fields,
    FieldEditor field,
  ) {
    if (!fields.remove(field)) return;
    edit(tab);
    WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
  }

  void closeTab(WorkspaceTab tab) {
    if (!_removeTab(tab)) return;
    notifyListeners();
    if (tab is RequestTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) => tab.dispose());
    }
  }

  bool _removeTab(WorkspaceTab tab) {
    final index = _tabs.indexOf(tab);
    if (index < 0) return false;
    _tabs.removeAt(index);
    if (index < _active || _active >= _tabs.length) {
      _active = math.max(0, _active - 1);
    }
    return true;
  }

  void selectRequestSection(RequestTab tab, int index) {
    tab.requestSection = index;
    notifyListeners();
  }

  void selectResponseSection(RequestTab tab, int index) {
    tab.responseSection = index;
    notifyListeners();
  }

  void selectResponseBodyFormat(RequestTab tab, ResponseBodyFormat format) {
    tab.responseBodyFormat = format;
    notifyListeners();
  }

  void selectPane(RequestTab tab, int index) {
    tab.showResponse = index == 1;
    notifyListeners();
  }

  void changeSplit(double split) {
    _split = split;
    notifyListeners();
  }

  void toggleSidebar({required bool compact}) {
    if (compact) {
      _narrowSidebarOpen = !_narrowSidebarOpen;
    } else {
      _wideSidebarVisible = !_wideSidebarVisible;
    }
    notifyListeners();
  }

  void changeSidebarWidth(double width) {
    if (_sidebarWidth == width) return;
    _sidebarWidth = width;
    notifyListeners();
  }

  void toggleResponse() {
    _responseVisible = !_responseVisible;
    notifyListeners();
  }

  Future<void> createCollection(String name) async {
    final session = _session;
    if (session == null || _disposed) return;
    _showCollection(session.createCollection(name).id);
    notifyListeners();
    await persist();
  }

  Future<void> createFolder(String parentId, String name) async {
    final session = _session;
    if (session == null || _disposed) return;
    final folder = session.createFolder(parentId, name);
    if (folder == null) return;
    _showCollection(folder.id);
    notifyListeners();
    await persist();
  }

  Future<ImportedCollection> loadCollection(
    CollectionImportSource source,
    String input,
  ) => _importer.load(source, input);

  Future<void> importCollection(ImportedCollection imported) async {
    final session = _session;
    if (session == null || _disposed) return;
    final collection = session.addImportedCollection(imported);
    _showCollection(collection.id);
    notifyListeners();
    await persist();
  }

  void _showCollection(String id) {
    final path = _session?.collectionPath(id);
    if (path != null) _expanded.addAll(path.map((item) => item.id));
    _showHistory = false;
    search.clear();
  }

  Future<void> deleteCollection(String id) async {
    final session = _session;
    if (session == null || _disposed) return;
    final collection = session.deleteCollection(id);
    if (collection == null) return;
    final deletedIds = collection.tree.map((node) => node.id).toSet();
    for (final tab in _tabs.whereType<CollectionTab>().toList()) {
      if (deletedIds.contains(tab.collection.id)) _removeTab(tab);
    }
    for (final node in collection.tree) {
      _expanded.remove(node.id);
      for (final item in node.requests) {
        _detach(item.id);
      }
    }
    notifyListeners();
    await persist();
  }

  Future<void> deleteSaved(String collectionId, String requestId) async {
    final session = _session;
    if (session == null || _disposed) return;
    if (!session.deleteRequest(collectionId, requestId)) return;
    _detach(requestId);
    notifyListeners();
    await persist();
  }

  void _detach(String id) {
    for (final tab in _tabs.whereType<RequestTab>().where(
      (tab) => tab.savedId == id,
    )) {
      tab.savedId = null;
      tab.dirty = true;
    }
  }

  Future<bool> updateSaved(RequestTab tab) async {
    if (_disposed || !_tabs.contains(tab)) return false;
    if (_session?.updateRequest(tab.savedId, tab.data) != true) return false;
    tab.dirty = false;
    notifyListeners();
    await persist();
    return true;
  }

  Future<void> saveNew(
    RequestTab tab, {
    required String name,
    String? collectionId,
    String? newCollection,
  }) async {
    final session = _session;
    if (_disposed || session == null || !_tabs.contains(tab)) return;
    if (collectionId == null && newCollection != null) {
      collectionId = session.createCollection(newCollection).id;
    }
    if (collectionId == null || session.collectionPath(collectionId) == null) {
      return;
    }
    final saved = session.addRequest(collectionId, name, tab.data);
    _showCollection(collectionId);
    tab.savedId = saved.id;
    tab.name = saved.name;
    tab.dirty = false;
    notifyListeners();
    await persist();
  }

  Future<void> clearHistory() async {
    final session = _session;
    if (session == null || _disposed) return;
    session.clearHistory();
    notifyListeners();
    await persist();
  }

  @override
  void dispose() {
    _disposed = true;
    search.dispose();
    for (final tab in _tabs.whereType<RequestTab>()) {
      tab.dispose();
    }
    super.dispose();
  }

  List<RequestCollection> _requestCollectionPath(RequestTab tab) {
    final savedId = tab.savedId;
    final historyCollectionId = tab.historyCollectionId;
    final path = savedId != null
        ? _session?.requestCollectionPath(savedId)
        : historyCollectionId == null
        ? null
        : _session?.collectionPath(historyCollectionId);
    return path ?? const [];
  }

  RequestVariables requestVariables(RequestTab tab) =>
      CollectionRequestContext.variableContextFor(_requestCollectionPath(tab));

  String curlCommand(RequestTab tab) => CurlRequest.format(
    CollectionRequestContext.resolve(tab.data, _requestCollectionPath(tab)),
  );

  Future<void> send(RequestTab tab) async {
    if (_disposed || !_tabs.contains(tab) || tab.operation != null) return;
    final original = tab.data;
    final hasScript = original.script.trim().isNotEmpty;
    tab.scriptOutput.clear();
    final path = _requestCollectionPath(tab);
    final RequestData data;
    try {
      data = CollectionRequestContext.resolve(original, path);
      if (!hasScript) data.uri;
    } on FormatException catch (error) {
      tab.error = error.message;
      tab.response = null;
      tab.showResponse = true;
      notifyListeners();
      return;
    }

    final started = DateTime.now();
    final operation = hasScript
        ? startScriptedRequest(
            transport: _transport,
            runner: _scriptRunner,
            request: data,
            variables: CollectionRequestContext.variablesFor(path),
            onLog: (line) {
              if (_disposed || !_tabs.contains(tab)) return;
              tab.scriptOutput.add(line);
              notifyListeners();
            },
          )
        : _transport.start(data);
    tab.operation = operation;
    tab.response = null;
    tab.error = null;
    tab.showResponse = true;
    tab.responseSection = 0;
    notifyListeners();

    ResponseData? response;
    String? error;
    try {
      response = await operation.response;
    } on RequestFailure catch (failure) {
      error = switch (failure.kind) {
        RequestFailureKind.timeout =>
          'The server did not finish responding within 30 seconds.',
        RequestFailureKind.tls =>
          'The TLS handshake failed. Check the server certificate.',
        RequestFailureKind.connection => 'Connection failed. ${failure.detail}',
        RequestFailureKind.invalid => failure.detail,
        RequestFailureKind.unknown => 'Request failed. ${failure.detail}',
      };
    } catch (exception) {
      error = 'Request failed. $exception';
    }
    if (_disposed || !_tabs.contains(tab) || tab.operation != operation) return;
    tab.operation = null;
    tab.response = response;
    tab.error = error;
    _session?.recordExchange(
      original,
      started,
      response?.status,
      collectionId: path.lastOrNull?.id,
    );
    notifyListeners();
    await persist();
  }

  void cancel(RequestTab tab) {
    final operation = tab.operation;
    if (operation == null) return;
    tab.operation = null;
    operation.cancel();
    tab.error = 'Request canceled.';
    notifyListeners();
  }
}
