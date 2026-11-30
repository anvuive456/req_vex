import 'dart:io';

import '../application/workspace_repository.dart';
import '../application/workspace_snapshot.dart';
import 'workspace_json_codec.dart';

class JsonWorkspaceRepository implements WorkspaceRepository {
  JsonWorkspaceRepository(this._resolveFile);

  final Future<File> Function() _resolveFile;
  final _codec = const WorkspaceJsonCodec();
  File? _file;
  Future<void> _pending = Future.value();

  @override
  Future<WorkspaceSnapshot> load() async {
    final file = _file ??= await _resolveFile();
    if (!await file.exists()) return WorkspaceSnapshot();
    return _codec.decode(await file.readAsString());
  }

  @override
  Future<void> save(WorkspaceSnapshot snapshot) {
    final contents = _codec.encode(snapshot);
    final write = _pending.then((_) async {
      final file = _file ??= await _resolveFile();
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(contents, flush: true);
      await temp.rename(file.path);
    });
    _pending = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }
}
