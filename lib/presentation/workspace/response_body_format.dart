import '../../domain/response_data.dart';

enum ResponseBodyFormat {
  json('JSON'),
  raw('Raw'),
  html('HTML');

  const ResponseBodyFormat(this.label);

  final String label;

  static ResponseBodyFormat initial(ResponseData response) {
    if (response.isJson) return json;
    for (final header in response.headers) {
      if (header.name.toLowerCase() != 'content-type') continue;
      final type = header.value.split(';').first.trim().toLowerCase();
      if (type == 'text/html' || type == 'application/xhtml+xml') return html;
    }
    return raw;
  }

  String text(ResponseData response) =>
      this == json && response.isJson ? response.body : response.rawBody;
}
