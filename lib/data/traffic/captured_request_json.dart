import '../../domain/traffic/captured_request.dart';

/// Decodes one `RVX {json}` record written by `assets/traffic/capture.py`.
CapturedRequest decodeCapturedRequest(Map<String, Object?> json) {
  String text(String key) => json[key]?.toString() ?? '';
  int? integer(String key) => switch (json[key]) {
    final num value => value.toInt(),
    _ => null,
  };

  final id = text('id');
  if (id.isEmpty) throw const FormatException('Captured request has no id.');
  return CapturedRequest(
    id: id,
    method: text('method'),
    url: text('url'),
    scheme: text('scheme'),
    protocol: text('protocol'),
    statusCode: integer('code'),
    mimeType: text('mime'),
    websocket: json['websocket'] == true,
    clientAddress: text('local'),
    clientPort: integer('port'),
    serverAddress: text('remote'),
    size: integer('size') ?? 0,
    durationMs: integer('duration'),
    requestHeaders: text('requestHeaders'),
    requestBody: text('requestBody'),
    responseHeaders: text('responseHeaders'),
    responseBody: text('responseBody'),
    error: text('error'),
  );
}
