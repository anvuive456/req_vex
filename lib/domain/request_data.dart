import 'field.dart';

const methods = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS'];

class RequestData {
  const RequestData({
    this.method = 'GET',
    this.url = '',
    this.params = const [],
    this.headers = const [],
    this.body = '',
  });

  final String method;
  final String url;
  final List<Field> params;
  final List<Field> headers;
  final String body;

  Uri get uri {
    final parsed = Uri.tryParse(url.trim());
    if (parsed == null ||
        !['http', 'https'].contains(parsed.scheme) ||
        parsed.host.isEmpty) {
      throw const FormatException('Enter a valid HTTP or HTTPS URL.');
    }

    final extra = params
        .where((field) => field.name.trim().isNotEmpty)
        .map(
          (field) =>
              '${Uri.encodeQueryComponent(field.name)}=${Uri.encodeQueryComponent(field.value)}',
        )
        .join('&');
    if (extra.isEmpty) return parsed;
    return parsed.replace(
      query: [if (parsed.hasQuery) parsed.query, extra].join('&'),
    );
  }
}
