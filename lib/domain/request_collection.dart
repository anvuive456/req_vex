import 'collection_settings.dart';
import 'saved_request.dart';

class RequestCollection {
  RequestCollection(
    this.id,
    this.name, [
    Iterable<SavedRequest> requests = const [],
    Iterable<RequestCollection> folders = const [],
    this.settings = const CollectionSettings(),
  ]) : requests = List.unmodifiable(requests),
       folders = List.unmodifiable(folders);

  final String id;
  final String name;
  final List<SavedRequest> requests;
  final List<RequestCollection> folders;
  final CollectionSettings settings;

  Iterable<RequestCollection> get tree sync* {
    yield this;
    for (final folder in folders) {
      yield* folder.tree;
    }
  }

  List<RequestCollection>? pathTo(String id) {
    if (this.id == id) return [this];
    for (final folder in folders) {
      final path = folder.pathTo(id);
      if (path != null) return [this, ...path];
    }
    return null;
  }

  RequestCollection withRequests(Iterable<SavedRequest> requests) =>
      RequestCollection(id, name, requests, folders, settings);

  RequestCollection withFolders(Iterable<RequestCollection> folders) =>
      RequestCollection(id, name, requests, folders, settings);

  RequestCollection withSettings(String name, CollectionSettings settings) =>
      RequestCollection(id, name, requests, folders, settings);
}
