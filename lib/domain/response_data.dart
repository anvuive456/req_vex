import 'field.dart';

class ResponseData {
  const ResponseData({
    required this.status,
    required this.reason,
    required this.elapsed,
    required this.bytes,
    required this.body,
    required this.headers,
    required this.truncated,
    required this.isJson,
    this.sourceUri,
    String? rawBody,
  }) : rawBody = rawBody ?? body;

  final int status;
  final String reason;
  final Duration elapsed;
  final int bytes;
  final String body;
  final String rawBody;
  final List<Field> headers;
  final bool truncated;
  final bool isJson;
  final Uri? sourceUri;
}
