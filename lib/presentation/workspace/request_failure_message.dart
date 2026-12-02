import '../../application/request_failure.dart';
import '../../application/request_failure_kind.dart';

/// The message shown in the Response pane when a send fails.
String? requestFailureMessage(Object error) => switch (error) {
  RequestFailure(kind: RequestFailureKind.timeout) =>
    'The server did not finish responding within 30 seconds.',
  RequestFailure(kind: RequestFailureKind.tls) =>
    'The TLS handshake failed. Check the server certificate.',
  RequestFailure(kind: RequestFailureKind.connection, :final detail) =>
    'Connection failed. $detail',
  RequestFailure(kind: RequestFailureKind.invalid, :final detail) => detail,
  RequestFailure(kind: RequestFailureKind.unknown, :final detail) =>
    'Request failed. $detail',
  _ => 'Request failed. $error',
};
