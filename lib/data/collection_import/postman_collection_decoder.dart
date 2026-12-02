import 'dart:convert';

import '../../application/collection_import/collection_import.dart';
import '../../domain/field.dart';
import '../../domain/request_data.dart';

class PostmanCollectionDecoder {
  const PostmanCollectionDecoder();

  ImportedCollection decode(Object? document) {
    if (document is! Map<Object?, Object?> ||
        document['info'] is! Map<Object?, Object?> ||
        document['item'] is! List<Object?>) {
      throw const FormatException(
        'Choose a Postman Collection v2 or v2.1 export.',
      );
    }

    final info = document['info'] as Map<Object?, Object?>;
    final name = info['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('The Postman collection has no name.');
    }
    final variables = <String, String>{
      for (final variable in _objects(document['variable']))
        if (variable['key'] is String &&
            variable['value'] != null &&
            variable['disabled'] != true)
          variable['key'] as String: variable['value'].toString(),
    };
    String substitute(String value) => value.replaceAllMapped(
      RegExp(r'\{\{([^{}]+)\}\}'),
      (match) => variables[match[1]] ?? match[0]!,
    );

    ImportedCollection readItems(List<Object?> items, String name) {
      final requests = <ImportedRequest>[];
      final folders = <ImportedCollection>[];
      for (final item in items) {
        if (item is! Map<Object?, Object?>) {
          throw const FormatException(
            'The Postman collection contains an invalid item.',
          );
        }
        final label = item['name']?.toString() ?? 'Untitled';
        if (item['item'] case final List<Object?> children) {
          folders.add(readItems(children, label));
        } else {
          requests.add((
            name: label,
            request: _request(item['request'], substitute),
          ));
        }
      }
      return ImportedCollection(name, requests, folders: folders);
    }

    return readItems(document['item'] as List<Object?>, name);
  }

  RequestData _request(Object? value, String Function(String) substitute) {
    if (value is String) return RequestData(url: substitute(value));
    if (value is! Map<Object?, Object?>) {
      throw const FormatException('A Postman item is missing its request.');
    }

    final source = value['url'];
    var url = switch (source) {
      String raw => raw,
      Map<Object?, Object?> url =>
        url['raw']?.toString() ?? _structuredUrl(url),
      _ => '',
    };
    var params = const <Field>[];
    if (source is Map<Object?, Object?>) {
      for (final variable in _objects(source['variable'])) {
        final name = variable['key'];
        final value = variable['value'];
        if (name is! String || value == null) continue;
        url = url.replaceAllMapped(
          RegExp(
            '/:${RegExp.escape(name)}'
            r'(?=[/?#]|$)',
          ),
          (_) => '/${Uri.encodeComponent(substitute(value.toString()))}',
        );
      }
      if (source['query'] case final List<Object?> query
          when query.isNotEmpty) {
        params = _fields(query, substitute);
        url = url.replaceFirst(RegExp(r'\?[^#]*'), '');
      }
    }

    final headers = _fields(value['header'], substitute);
    var body = '';
    var bodyMode = RequestBodyMode.raw;
    var bodyFields = const <RequestBodyField>[];
    final spec = value['body'];
    if (spec is Map<Object?, Object?> && spec['disabled'] != true) {
      switch (spec['mode']) {
        case 'raw':
          body = substitute(spec['raw']?.toString() ?? '');
          final options = spec['options'];
          if (options is Map<Object?, Object?> &&
              options['raw'] is Map<Object?, Object?> &&
              (options['raw'] as Map<Object?, Object?>)['language'] == 'json') {
            _addContentType(headers, 'application/json');
            bodyMode = RequestBodyMode.json;
          }
        case 'urlencoded':
          bodyMode = RequestBodyMode.urlEncoded;
          bodyFields = _bodyFields(spec['urlencoded'], substitute);
        case 'formdata':
          bodyMode = RequestBodyMode.formData;
          bodyFields = _bodyFields(spec['formdata'], substitute);
        case 'graphql':
          final graphql = spec['graphql'];
          if (graphql is Map<Object?, Object?>) {
            final variables = substitute(
              graphql['variables']?.toString() ?? '',
            );
            body = jsonEncode({
              'query': substitute(graphql['query']?.toString() ?? ''),
              if (variables.trim().isNotEmpty)
                'variables': jsonDecode(variables),
            });
            _addContentType(headers, 'application/json');
            bodyMode = RequestBodyMode.json;
          }
      }
    }

    return RequestData(
      method: value['method']?.toString().toUpperCase() ?? 'GET',
      url: substitute(url),
      params: params,
      headers: headers,
      body: body,
      bodyMode: bodyMode,
      bodyFields: bodyFields,
    );
  }

  String _structuredUrl(Map<Object?, Object?> source) {
    final host = source['host'];
    final path = source['path'];
    return [
      if (source['protocol'] case final String protocol) '$protocol://',
      if (host is List<Object?>) host.join('.') else if (host is String) host,
      if (source['port'] case final String port) ':$port',
      if (path is List<Object?> && path.isNotEmpty) '/${path.join('/')}',
      if (path is String) '/$path',
      if (source['hash'] case final String hash) '#$hash',
    ].join();
  }

  List<Field> _fields(Object? value, String Function(String) substitute) => [
    for (final field in _objects(value))
      if (field['disabled'] != true && field['key'] is String)
        Field(
          substitute(field['key'] as String),
          substitute(field['value']?.toString() ?? ''),
        ),
  ];

  List<RequestBodyField> _bodyFields(
    Object? value,
    String Function(String) substitute,
  ) => [
    for (final field in _objects(value))
      if (field['disabled'] != true && field['key'] is String)
        RequestBodyField(
          substitute(field['key'] as String),
          substitute(field['value']?.toString() ?? ''),
          type: field['type'] == 'file'
              ? RequestBodyFieldType.file
              : RequestBodyFieldType.text,
        ),
  ];

  void _addContentType(List<Field> headers, String mediaType) {
    if (!headers.any((header) => header.name.toLowerCase() == 'content-type')) {
      headers.add(Field('Content-Type', mediaType));
    }
  }

  Iterable<Map<Object?, Object?>> _objects(Object? value) =>
      value is List<Object?>
      ? value.whereType<Map<Object?, Object?>>()
      : const <Map<Object?, Object?>>[];
}
