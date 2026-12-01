import 'request_data.dart';

class HistoryEntry {
  const HistoryEntry(this.request, this.at, this.status, {this.collectionId});

  final RequestData request;
  final DateTime at;
  final int? status;
  final String? collectionId;
}
