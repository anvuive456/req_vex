import '../domain/collection_settings.dart';
import '../domain/history_entry.dart';
import '../domain/request_collection.dart';
import '../domain/request_data.dart';
import '../domain/saved_request.dart';
import 'collection_import/collection_import.dart';
import 'workspace_repository.dart';
import 'workspace_snapshot.dart';

class WorkspaceSession {
  WorkspaceSession._(this._repository, this._snapshot);

  final WorkspaceRepository _repository;
  WorkspaceSnapshot _snapshot;
  int _nextId = 0;

  WorkspaceSnapshot get snapshot => _snapshot;

  static Future<WorkspaceSession> open(WorkspaceRepository repository) async =>
      WorkspaceSession._(repository, await repository.load());

  Future<void> persist() => _repository.save(_snapshot);

  RequestCollection createCollection(String name) {
    final collection = RequestCollection(_id(), name);
    _setCollections([..._snapshot.collections, collection]);
    return collection;
  }

  RequestCollection addImportedCollection(ImportedCollection imported) {
    final collection = _materialize(imported);
    _setCollections([..._snapshot.collections, collection]);
    return collection;
  }

  RequestCollection _materialize(ImportedCollection imported) =>
      RequestCollection(_id(), imported.name, [
        for (final item in imported.requests)
          SavedRequest(_id(), item.name, item.request),
      ], imported.folders.map(_materialize));

  List<RequestCollection>? collectionPath(String id) {
    for (final collection in _snapshot.collections) {
      final path = collection.pathTo(id);
      if (path != null) return path;
    }
    return null;
  }

  List<RequestCollection>? requestCollectionPath(String requestId) {
    for (final collection in _snapshot.collections.expand(
      (root) => root.tree,
    )) {
      if (collection.requests.any((request) => request.id == requestId)) {
        return collectionPath(collection.id);
      }
    }
    return null;
  }

  bool updateCollectionSettings(
    String id,
    String name,
    CollectionSettings settings,
  ) {
    final path = collectionPath(id);
    if (path == null) return false;
    _replaceCollection(path, path.last.withSettings(name, settings));
    return true;
  }

  RequestCollection? createFolder(String parentId, String name) {
    final path = collectionPath(parentId);
    if (path == null) return null;
    final folder = RequestCollection(_id(), name);
    final parent = path.last;
    _replaceCollection(path, parent.withFolders([...parent.folders, folder]));
    return folder;
  }

  RequestCollection? deleteCollection(String id) {
    final path = collectionPath(id);
    if (path == null) return null;
    if (path.length == 1) {
      _setCollections(_snapshot.collections.where((item) => item.id != id));
    } else {
      final parent = path[path.length - 2];
      _replaceCollection(
        path.sublist(0, path.length - 1),
        parent.withFolders(parent.folders.where((folder) => folder.id != id)),
      );
    }
    return path.last;
  }

  bool deleteRequest(String collectionId, String requestId) {
    final path = collectionPath(collectionId);
    if (path == null) return false;
    final collection = path.last;
    final remaining = collection.requests.where((item) => item.id != requestId);
    if (remaining.length == collection.requests.length) return false;
    _replaceCollection(path, collection.withRequests(remaining));
    return true;
  }

  bool updateRequest(String? id, RequestData data) {
    if (id == null) return false;
    for (final collection in _snapshot.collections.expand(
      (root) => root.tree,
    )) {
      final index = collection.requests.indexWhere((item) => item.id == id);
      if (index < 0) continue;
      final requests = [...collection.requests];
      final previous = requests[index];
      requests[index] = SavedRequest(previous.id, previous.name, data);
      _replaceCollection(
        collectionPath(collection.id)!,
        collection.withRequests(requests),
      );
      return true;
    }
    return false;
  }

  SavedRequest addRequest(String collectionId, String name, RequestData data) {
    final path = collectionPath(collectionId);
    if (path == null) throw StateError('Collection or folder not found.');
    final collection = path.last;
    final saved = SavedRequest(_id(), name, data);
    _replaceCollection(
      path,
      collection.withRequests([...collection.requests, saved]),
    );
    return saved;
  }

  void recordExchange(
    RequestData request,
    DateTime at,
    int? status, {
    String? collectionId,
  }) {
    _setHistory([
      HistoryEntry(request, at, status, collectionId: collectionId),
      ..._snapshot.history.take(199),
    ]);
  }

  void clearHistory() => _setHistory(const []);

  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';

  void _replaceCollection(
    List<RequestCollection> path,
    RequestCollection replacement,
  ) {
    for (var index = path.length - 2; index >= 0; index--) {
      final parent = path[index];
      replacement = parent.withFolders(
        parent.folders.map(
          (item) => item.id == replacement.id ? replacement : item,
        ),
      );
    }
    _setCollections(
      _snapshot.collections.map(
        (item) => item.id == replacement.id ? replacement : item,
      ),
    );
  }

  void _setCollections(Iterable<RequestCollection> collections) {
    _snapshot = WorkspaceSnapshot(
      collections: collections,
      history: _snapshot.history,
    );
  }

  void _setHistory(Iterable<HistoryEntry> history) {
    _snapshot = WorkspaceSnapshot(
      collections: _snapshot.collections,
      history: history,
    );
  }
}
