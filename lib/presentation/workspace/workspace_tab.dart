import '../../domain/request_collection.dart';

abstract class WorkspaceTab {
  String get title;
  bool get dirty;
}

class CollectionTab implements WorkspaceTab {
  CollectionTab(this.collection);

  RequestCollection collection;

  @override
  bool dirty = false;

  @override
  String get title => collection.name;
}
