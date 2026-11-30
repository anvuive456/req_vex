import 'saved_request.dart';

class RequestCollection {
  RequestCollection(
    this.id,
    this.name, [
    Iterable<SavedRequest> requests = const [],
  ]) : requests = List.unmodifiable(requests);

  final String id;
  final String name;
  final List<SavedRequest> requests;

  RequestCollection withRequests(Iterable<SavedRequest> requests) =>
      RequestCollection(id, name, requests);
}
