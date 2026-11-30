import 'workspace_snapshot.dart';

abstract interface class WorkspaceRepository {
  Future<WorkspaceSnapshot> load();
  Future<void> save(WorkspaceSnapshot snapshot);
}
