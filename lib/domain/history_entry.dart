import 'request_data.dart';

class HistoryEntry {
  const HistoryEntry(this.request, this.at, this.status);

  final RequestData request;
  final DateTime at;
  final int? status;
}
