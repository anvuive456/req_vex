import '../domain/history_entry.dart';
import '../domain/request_collection.dart';
import '../domain/request_data.dart';
import '../domain/saved_request.dart';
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

  void deleteCollection(String id) => _setCollections(
    _snapshot.collections.where((collection) => collection.id != id),
  );

  void deleteRequest(String collectionId, String requestId) {
    final collection = _snapshot.collections.firstWhere(
      (item) => item.id == collectionId,
    );
    _replaceCollection(
      collection.withRequests(
        collection.requests.where((item) => item.id != requestId),
      ),
    );
  }

  bool updateRequest(String? id, RequestData data) {
    if (id == null) return false;
    for (final collection in _snapshot.collections) {
      final index = collection.requests.indexWhere((item) => item.id == id);
      if (index < 0) continue;
      final requests = [...collection.requests];
      final previous = requests[index];
      requests[index] = SavedRequest(previous.id, previous.name, data);
      _replaceCollection(collection.withRequests(requests));
      return true;
    }
    return false;
  }

  SavedRequest addRequest(String collectionId, String name, RequestData data) {
    final collection = _snapshot.collections.firstWhere(
      (item) => item.id == collectionId,
    );
    final saved = SavedRequest(_id(), name, data);
    _replaceCollection(
      collection.withRequests([...collection.requests, saved]),
    );
    return saved;
  }

  void recordExchange(RequestData request, DateTime at, int? status) {
    _setHistory([
      HistoryEntry(request, at, status),
      ..._snapshot.history.take(199),
    ]);
  }

  void clearHistory() => _setHistory(const []);

  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';

  void _replaceCollection(RequestCollection replacement) => _setCollections(
    _snapshot.collections.map(
      (item) => item.id == replacement.id ? replacement : item,
    ),
  );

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
