import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../../application/collection_request_context.dart';
import '../../application/request_runner.dart';
import '../../application/request_transport.dart';
import '../../application/workspace_repository.dart';
import '../../application/workspace_session.dart';
import '../../application/workspace_snapshot.dart';
import '../../domain/collection_settings.dart';
import '../../domain/history_entry.dart';
import '../../domain/request_collection.dart';
import '../../domain/request_data.dart';
import '../../domain/response_data.dart';
import '../../domain/saved_request.dart';
import 'field_editor.dart';
import 'request_failure_message.dart';
import 'request_tab.dart';
import 'response_body_format.dart';
import 'sidebar_filter.dart';
import 'workspace_layout.dart';
import 'workspace_tab.dart';

/// Open tabs, the persisted workspace, and request sending.
class WorkspaceViewModel extends ChangeNotifier {
  WorkspaceViewModel(
    this._repository,
    this._runner,
    this._importer,
    this.layout,
  );

  final WorkspaceRepository _repository;
  final RequestRunner _runner;
  final CollectionImporter _importer;
  final WorkspaceLayout layout;
  final filter = SidebarFilter();
  final _tabs = <WorkspaceTab>[RequestTab(const RequestData())];
  WorkspaceSession? _session;
  String? _storageError;
  String? _writeError;
  bool _opening = false;
  bool _disposed = false;
  bool _showHistory = false;
  int _active = 0;

  List<WorkspaceTab> get tabs => List.unmodifiable(_tabs);
  WorkspaceTab? get activeTab => _tabs.elementAtOrNull(_active);
  WorkspaceSnapshot? get snapshot => _session?.snapshot;
  String? get storageError => _storageError;
  String? get writeError => _writeError;

  /// Whether the sidebar lists History rather than Collections.
  bool get showHistory => _showHistory;

  List<HistoryEntry> get filteredHistory =>
      filter.history(snapshot?.history ?? const []);

  List<RequestCollection> get filteredCollections =>
      filter.collections(snapshot?.collections ?? const []);

  // Sidebar

  void filterChanged() => notifyListeners();

  void toggleCollection(String id) {
    filter.toggle(id);
    notifyListeners();
  }

  void showList({required bool history}) {
    if (_showHistory != history) filter.search.clear();
    _showHistory = history;
    notifyListeners();
  }

  // Storage

  Future<void> openStore() async {
    if (_opening || _session != null || _disposed) return;
    _opening = true;
    _storageError = null;
    notifyListeners();
    try {
      final session = await WorkspaceSession.open(_repository);
      if (_disposed) return;
      _session = session;
      filter.expandAll(session.snapshot.collections.map((item) => item.id));
    } on Object {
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
    } on Object {
      if (_disposed) return;
      _writeError = 'Workspace changes could not be written to disk.';
    }
    notifyListeners();
  }

  // Tabs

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
    layout.dismissSidebar();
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

  // Request tab editing

  void edit(RequestTab tab) {
    tab.ensureInputRows();
    tab.dirty = true;
    if (tab.operation == null) tab.error = null;
    notifyListeners();
  }

  void changeMethod(RequestTab tab, String method) {
    tab.method = method;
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

  // Collections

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
    if (path != null) filter.expandAll(path.map((item) => item.id));
    _showHistory = false;
    filter.search.clear();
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
      filter.collapse(node.id);
      for (final item in node.requests) {
        _detach(item.id);
      }
    }
    notifyListeners();
    await persist();
  }

  // Saved requests and history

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

  // Sending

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

  Future<void> send(RequestTab tab) async {
    if (_disposed || !_tabs.contains(tab) || tab.operation != null) return;
    final original = tab.data;
    final path = _requestCollectionPath(tab);
    tab.scriptOutput.clear();
    final started = DateTime.now();
    final RequestOperation operation;
    try {
      operation = _runner.start(
        original,
        path,
        onLog: (line) {
          if (_disposed || !_tabs.contains(tab)) return;
          tab.scriptOutput.add(line);
          notifyListeners();
        },
      );
    } on FormatException catch (error) {
      tab.error = error.message;
      tab.response = null;
      tab.showResponse = true;
      notifyListeners();
      return;
    }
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
    } on Object catch (failure) {
      error = requestFailureMessage(failure);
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

  @override
  void dispose() {
    _disposed = true;
    filter.dispose();
    for (final tab in _tabs.whereType<RequestTab>()) {
      tab.dispose();
    }
    super.dispose();
  }
}
