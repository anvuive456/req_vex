import 'request_failure_kind.dart';

class RequestFailure implements Exception {
  const RequestFailure(this.kind, [this.detail]);

  final RequestFailureKind kind;
  final String? detail;
}
