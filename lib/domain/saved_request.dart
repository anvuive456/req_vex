import 'request_data.dart';

class SavedRequest {
  const SavedRequest(this.id, this.name, this.request);

  final String id;
  final String name;
  final RequestData request;
}
