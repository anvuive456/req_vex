import 'dart:convert';

import '../domain/field.dart';
import '../domain/request_data.dart';
import 'curl_shell_words.dart';

abstract final class CurlRequest {
  static RequestData parse(String input) => _CurlImport(input).parse();

  static String format(RequestData request) {
    final uri = request.uri;
    final multipart = request.bodyMode == RequestBodyMode.formData;
    final headers = [
      for (final field in request.headers)
        if (field.name.trim().isNotEmpty &&
            (!multipart ||
                ![
                  'content-type',
                  'content-length',
                ].contains(field.name.trim().toLowerCase())))
          field,
    ];
    final contentType = switch (request.bodyMode) {
      RequestBodyMode.json => 'application/json',
      RequestBodyMode.urlEncoded => 'application/x-www-form-urlencoded',
      _ => null,
    };
    if (contentType != null && !_hasHeader(headers, 'content-type')) {
      headers.add(Field('Content-Type', contentType));
    }

    final body = switch (request.bodyMode) {
      RequestBodyMode.raw || RequestBodyMode.json => request.body,
      RequestBodyMode.urlEncoded => encodeFormFields(request.bodyFields),
      RequestBodyMode.formData => '',
    };
    // curl adds a default Content-Type for --data-raw.
    final suppressContentType =
        body.isNotEmpty && !_hasHeader(headers, 'content-type');
    final fields = request.bodyFields.where(
      (field) => field.name.trim().isNotEmpty,
    );
    final args = [
      'curl --disable --globoff',
      if (request.method == 'HEAD' && body.isEmpty && !multipart)
        '--head'
      else
        '--request ${quoteCurlWord(request.method)}',
      '--url ${quoteCurlWord(uri.toString())}',
      for (final field in headers)
        '--header ${quoteCurlWord(_headerArgument(field))}',
      if (suppressContentType) "--header 'Content-Type:'",
      if (body.isNotEmpty) '--data-raw ${quoteCurlWord(body)}',
      if (multipart)
        for (final field in fields)
          if (field.type == RequestBodyFieldType.file)
            '--form ${quoteCurlWord(_fileForm(field))}'
          else
            '--form-string ${quoteCurlWord('${_formName(field)}=${field.value}')}',
    ];
    return args.join(' \\\n  ');
  }

  static String _headerArgument(Field field) =>
      field.value.isEmpty ? '${field.name};' : '${field.name}: ${field.value}';

  static String _formName(RequestBodyField field) {
    if (field.name.contains('=')) {
      throw const FormatException(
        'cURL form names cannot contain an equals sign.',
      );
    }
    return field.name;
  }

  static String _fileForm(RequestBodyField field) {
    if (field.filePath.isEmpty) {
      throw FormatException(
        'Choose a file for "${field.name}" before copying as cURL.',
      );
    }
    final path = field.filePath.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
    return '${_formName(field)}=@"$path"';
  }
}

class _CurlImport {
  _CurlImport(this.input);

  final String input;
  final headers = <Field>[];
  final forms = <RequestBodyField>[];
  final data = <String>[];
  final json = <String>[];
  String? url;
  String? method;
  String? user;
  final cookies = <String>[];
  bool get = false;
  bool head = false;
  final suppressed = <String>{};

  static const _shortOptions = {
    'X': 'request',
    'H': 'header',
    'd': 'data',
    'F': 'form',
    'u': 'user',
    'b': 'cookie',
    'A': 'user-agent',
    'e': 'referer',
    'G': 'get',
    'I': 'head',
    's': 'silent',
    'S': 'show-error',
    'v': 'verbose',
    'g': 'globoff',
    'i': 'include',
    'q': 'disable',
  };
  static const _noValue = {
    'get',
    'head',
    'silent',
    'show-error',
    'verbose',
    'globoff',
    'include',
    'show-headers',
    'compressed',
    'disable',
    'basic',
  };
  static const _takesValue = {
    'request',
    'header',
    'data',
    'data-ascii',
    'data-raw',
    'data-binary',
    'data-urlencode',
    'json',
    'form',
    'form-string',
    'url',
    'user',
    'cookie',
    'user-agent',
    'referer',
  };

  RequestData parse() {
    final words = curlShellWords(input.trim());
    if (words.isEmpty ||
        !['curl', 'curl.exe'].contains(words.first.toLowerCase())) {
      throw const FormatException('Paste a command starting with curl.');
    }
    var positional = false;
    var index = 1;
    String valueFor(String flag) {
      if (index >= words.length) {
        throw FormatException('Missing value for $flag.');
      }
      return words[index++];
    }

    while (index < words.length) {
      final word = words[index++];
      if (!positional && word == '--') {
        positional = true;
      } else if (positional || !word.startsWith('-')) {
        _setUrl(word);
      } else if (word.startsWith('--')) {
        final equal = word.indexOf('=');
        final name = equal < 0 ? word.substring(2) : word.substring(2, equal);
        if (_noValue.contains(name) && equal < 0) {
          _apply(name);
        } else if (_takesValue.contains(name)) {
          _apply(name, equal < 0 ? valueFor(word) : word.substring(equal + 1));
        } else {
          throw FormatException('cURL option --$name is not supported.');
        }
      } else {
        if (word.length == 1) {
          throw const FormatException('Expected a cURL option or URL.');
        }
        for (var i = 1; i < word.length; i++) {
          final flag = '-${word[i]}';
          final name = _shortOptions[word[i]];
          if (name == null) {
            throw FormatException('cURL option $flag is not supported.');
          }
          if (_takesValue.contains(name)) {
            _apply(
              name,
              i + 1 < word.length ? word.substring(i + 1) : valueFor(flag),
            );
            break;
          }
          _apply(name);
        }
      }
    }
    return _request();
  }

  void _setUrl(String value) {
    if (url != null) throw const FormatException('Import one URL at a time.');
    url = value;
  }

  void _apply(String name, [String value = '']) {
    switch (name) {
      case 'get':
        get = true;
      case 'head':
        head = true;
      case 'url':
        _setUrl(value);
      case 'request':
        if (!RegExp(r'^[A-Za-z][A-Za-z0-9-]*$').hasMatch(value)) {
          throw const FormatException('Enter a valid HTTP method.');
        }
        method = value;
      case 'header':
        _addHeader(value);
      case 'user':
        if (!value.contains(':')) {
          throw const FormatException(
            'Use username:password for cURL Basic auth.',
          );
        }
        user = 'Basic ${base64Encode(utf8.encode(value))}';
      case 'cookie':
        if (!value.contains('=')) {
          throw const FormatException(
            'Cookie files cannot be imported. Use name=value.',
          );
        }
        cookies.add(value);
      case 'user-agent':
        headers.add(Field('User-Agent', value));
      case 'referer':
        headers.add(Field('Referer', value));
      case 'data-raw':
        data.add(value);
      case 'data-urlencode':
        data.add(_encodeData(value));
      case 'data' || 'data-ascii' || 'data-binary' || 'json':
        if (value.startsWith('@')) {
          throw const FormatException(
            'File and stdin bodies cannot be imported as text.',
          );
        }
        (name == 'json' ? json : data).add(value);
      case 'form' || 'form-string':
        _addForm(value, literal: name == 'form-string');
    }
  }

  void _addHeader(String value) {
    final colon = value.indexOf(':');
    if (colon < 0 && value.endsWith(';') && value.length > 1) {
      headers.add(Field(value.substring(0, value.length - 1).trim(), ''));
      return;
    }
    if (colon <= 0 || value.startsWith('@')) {
      throw const FormatException('Use a header in the form Name: value.');
    }
    final name = value.substring(0, colon).trim();
    final content = value.substring(colon + 1).trimLeft();
    if (name.isEmpty || RegExp(r'[\r\n]').hasMatch(value)) {
      throw const FormatException('Use a single line for each header.');
    }
    if (content.isEmpty) {
      suppressed.add(name.toLowerCase());
    } else {
      headers.add(Field(name, content));
    }
  }

  String _encodeData(String value) {
    final equal = value.indexOf('=');
    final at = value.indexOf('@');
    if (at >= 0 && (equal < 0 || at < equal)) {
      throw const FormatException(
        'File and stdin data cannot be URL-encoded during import.',
      );
    }
    final content = equal < 0 ? value : value.substring(equal + 1);
    return '${equal > 0 ? value.substring(0, equal + 1) : ''}'
        '${Uri.encodeQueryComponent(content).replaceAll('+', '%20')}';
  }

  void _addForm(String input, {required bool literal}) {
    final equal = input.indexOf('=');
    if (equal < 1) {
      throw const FormatException(
        'Use a multipart field in the form name=value.',
      );
    }
    final name = input.substring(0, equal);
    final value = input.substring(equal + 1);
    if (literal) {
      forms.add(RequestBodyField(name, value));
      return;
    }
    if (value.startsWith('<') ||
        (!value.startsWith('@') && value.contains(';'))) {
      throw const FormatException(
        'Multipart part files and custom attributes are not supported.',
      );
    }
    if (!value.startsWith('@')) {
      forms.add(RequestBodyField(name, value));
      return;
    }
    var path = value.substring(1);
    if (path.startsWith('"')) {
      if (!RegExp(r'^"(?:\\.|[^"\\])*"$').hasMatch(path)) {
        throw const FormatException(
          'Multipart file attributes are not supported.',
        );
      }
      path = path
          .substring(1, path.length - 1)
          .replaceAllMapped(RegExp(r'\\(["\\])'), (match) => match[1]!);
    } else if (path.contains(',') || path.contains(';')) {
      throw const FormatException(
        'Use one file per multipart field, with no custom attributes.',
      );
    }
    if (path.isEmpty || path == '-') {
      throw const FormatException(
        'Use a file path for the multipart attachment.',
      );
    }
    forms.add(
      RequestBodyField(
        name,
        path,
        type: RequestBodyFieldType.file,
        filePath: path,
      ),
    );
  }

  RequestData _request() {
    final address = url;
    if (address == null) {
      throw const FormatException('The cURL command has no URL.');
    }
    var uri = RequestData(url: address).uri;
    final hasData = data.isNotEmpty || json.isNotEmpty;
    if ((json.isNotEmpty && data.isNotEmpty) ||
        (forms.isNotEmpty && (hasData || get || head)) ||
        (head && hasData && !get)) {
      throw const FormatException(
        'The cURL command combines incompatible body options.',
      );
    }
    void addHeader(String name, String value) {
      final key = name.toLowerCase();
      if (!suppressed.contains(key) && !_hasHeader(headers, key)) {
        headers.add(Field(name, value));
      }
    }

    if (user case final String value) addHeader('Authorization', value);
    if (cookies.isNotEmpty) addHeader('Cookie', cookies.join('; '));
    var body = json.isNotEmpty ? json.join() : data.join('&');
    if (get && body.isNotEmpty) {
      uri = uri.replace(
        query: [if (uri.query.isNotEmpty) uri.query, body].join('&'),
      );
      body = '';
    }
    if (json.isNotEmpty) addHeader('Accept', 'application/json');
    if (!get && hasData) {
      addHeader(
        'Content-Type',
        json.isNotEmpty
            ? 'application/json'
            : 'application/x-www-form-urlencoded',
      );
    }
    final type = _bodyType(headers);
    final fields =
        type == 'application/x-www-form-urlencoded' && body.isNotEmpty
        ? _formFields(body)
        : null;
    final mode = switch (type) {
      _ when forms.isNotEmpty => RequestBodyMode.formData,
      _ when fields != null => RequestBodyMode.urlEncoded,
      'application/json' when body.isNotEmpty => RequestBodyMode.json,
      final String vendor when vendor.endsWith('+json') && body.isNotEmpty =>
        RequestBodyMode.json,
      _ => RequestBodyMode.raw,
    };
    final params = uri.hasQuery ? _formFields(uri.query) : null;
    return RequestData(
      url: params == null
          ? uri.toString()
          : uri.toString().replaceFirst(RegExp(r'\?[^#]*'), ''),
      method:
          method ??
          (head
              ? 'HEAD'
              : get
              ? 'GET'
              : hasData || forms.isNotEmpty
              ? 'POST'
              : 'GET'),
      headers: headers,
      params: params ?? [],
      body: mode.usesFields ? '' : body,
      bodyMode: mode,
      bodyFields: fields ?? forms,
    );
  }
}

List<RequestBodyField>? _formFields(String encoded) {
  if (encoded.isEmpty) return null;
  List<RequestBodyField> fields;
  try {
    fields = [
      for (final entry in encoded.split('&'))
        if (entry.indexOf('=') case final int equal when equal > 0)
          RequestBodyField(
            Uri.decodeQueryComponent(entry.substring(0, equal)),
            Uri.decodeQueryComponent(entry.substring(equal + 1)),
          ),
    ];
  } on FormatException {
    return null;
    // Uri.decodeQueryComponent throws ArgumentError for malformed escapes.
    // ignore: avoid_catching_errors
  } on ArgumentError {
    return null;
  }
  // Only expose fields if Req Vex can reproduce the original wire encoding.
  return encodeFormFields(fields) == encoded ? fields : null;
}

bool _hasHeader(List<Field> headers, String name) =>
    headers.any((field) => field.name.trim().toLowerCase() == name);

String? _bodyType(List<Field> headers) => headers
    .where((field) => field.name.trim().toLowerCase() == 'content-type')
    .firstOrNull
    ?.value
    .split(';')
    .first
    .trim()
    .toLowerCase();
