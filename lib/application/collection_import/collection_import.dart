import '../../domain/request_data.dart';

enum CollectionImportSource { postman, url, text }

typedef ImportedRequest = ({String name, RequestData request});

class ImportedCollection {
  ImportedCollection(
    this.name,
    Iterable<ImportedRequest> requests, {
    Iterable<ImportedCollection> folders = const [],
  }) : requests = List.unmodifiable(requests),
       folders = List.unmodifiable(folders);

  final String name;
  final List<ImportedRequest> requests;
  final List<ImportedCollection> folders;
}

typedef CollectionDocument = ({String text, Uri? location});

abstract interface class CollectionImportRepository {
  Future<CollectionDocument> read(String input);
}

abstract interface class CollectionImportStrategy {
  Future<ImportedCollection> load(String input);
}

class CollectionImporter {
  const CollectionImporter(this._strategies);

  final Map<CollectionImportSource, CollectionImportStrategy> _strategies;

  Future<ImportedCollection> load(
    CollectionImportSource source,
    String input,
  ) => _strategies[source]!.load(input);
}
