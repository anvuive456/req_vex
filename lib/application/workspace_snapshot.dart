import '../domain/history_entry.dart';
import '../domain/request_collection.dart';

class WorkspaceSnapshot {
  WorkspaceSnapshot({
    Iterable<RequestCollection> collections = const [],
    Iterable<HistoryEntry> history = const [],
  }) : collections = List.unmodifiable(collections),
       history = List.unmodifiable(history);

  final List<RequestCollection> collections;
  final List<HistoryEntry> history;
}
