import 'field.dart';

const methods = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS'];

enum RequestBodyMode {
  raw,
  json,
  formData,
  urlEncoded;

  bool get usesFields => this == formData || this == urlEncoded;
}

enum RequestBodyFieldType { text, file }

class RequestBodyField extends Field {
  const RequestBodyField(
    super.name,
    super.value, {
    super.enabled,
    this.type = RequestBodyFieldType.text,
    this.filePath = '',
  });

  final RequestBodyFieldType type;
  final String filePath;
}

String encodeFormFields(Iterable<RequestBodyField> fields) => fields
    .where(
      (field) =>
          field.enabled &&
          field.name.trim().isNotEmpty &&
          field.type == RequestBodyFieldType.text,
    )
    .map(
      (field) =>
          '${Uri.encodeQueryComponent(field.name)}=${Uri.encodeQueryComponent(field.value)}',
    )
    .join('&');

class RequestData {
  const RequestData({
    this.method = 'GET',
    this.url = '',
    this.params = const [],
    this.headers = const [],
    this.body = '',
    this.script = '',
    this.bodyMode = RequestBodyMode.raw,
    this.bodyFields = const [],
  });

  final String method;
  final String url;
  final List<Field> params;
  final List<Field> headers;
  final String body;
  final String script;
  final RequestBodyMode bodyMode;
  final List<RequestBodyField> bodyFields;

  Uri get uri {
    final parsed = Uri.tryParse(url.trim());
    if (parsed == null ||
        !['http', 'https'].contains(parsed.scheme) ||
        parsed.host.isEmpty) {
      throw const FormatException('Enter a valid HTTP or HTTPS URL.');
    }

    final extra = params
        .where((field) => field.enabled && field.name.trim().isNotEmpty)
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
