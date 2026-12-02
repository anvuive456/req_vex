import 'dart:convert';

import '../../application/collection_import/collection_import.dart';
import '../../domain/field.dart';
import '../../domain/request_data.dart';

class OpenApiCollectionDecoder {
  const OpenApiCollectionDecoder();

  static const _missing = Object();
  static const _prettyJson = JsonEncoder.withIndent('  ');

  ImportedCollection decode(Object? document, {Uri? location}) {
    if (document is! Map<Object?, Object?> ||
        document['openapi'] is! String ||
        !(document['openapi'] as String).startsWith('3.')) {
      throw const FormatException(
        'Provide an OpenAPI 3 document in JSON or YAML.',
      );
    }
    final title = _object(document['info'])['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException(
        'The OpenAPI document is missing info.title.',
      );
    }

    final parents = <String, String?>{};
    for (final tag in _list(
      document['tags'],
    ).whereType<Map<Object?, Object?>>()) {
      final name = tag['name'];
      final parent = tag['parent'];
      if (name is String && name.trim().isNotEmpty) {
        parents[name] = parent is String ? parent : null;
      }
    }
    final root = _OpenApiFolder();
    for (final entry in _object(document['paths']).entries) {
      final path = entry.key;
      if (path is! String || !path.startsWith('/')) continue;
      final pathItem = _resolve(entry.value, document);
      for (final method in [...methods, 'TRACE']) {
        final key = method.toLowerCase();
        if (!pathItem.containsKey(key)) continue;
        final operation = _resolve(pathItem[key], document);
        if (operation.isEmpty) continue;
        final base = _baseUrl(
          operation['servers'] ?? pathItem['servers'] ?? document['servers'],
          location,
        );
        final tag = _list(
          operation['tags'],
        ).whereType<String>().where((tag) => tag.trim().isNotEmpty).firstOrNull;
        var folder = root;
        if (tag != null) {
          for (final name in _folderPath(tag, parents)) {
            folder = folder.children.putIfAbsent(name, _OpenApiFolder.new);
          }
        }
        folder.requests.add((
          name:
              (operation['summary'] ??
                      operation['operationId'] ??
                      '$method $path')
                  .toString(),
          request: _request(method, path, base, pathItem, operation, document),
        ));
      }
    }
    if (root.requests.isEmpty && root.children.isEmpty) {
      throw const FormatException(
        'The OpenAPI document has no importable HTTP operations.',
      );
    }
    return root.toCollection(title);
  }

  Iterable<String> _folderPath(String tag, Map<String, String?> parents) {
    final path = <String>[tag];
    final seen = <String>{tag};
    var parent = parents[tag];
    while (parent != null && parents.containsKey(parent)) {
      if (!seen.add(parent)) return [tag];
      path.add(parent);
      parent = parents[parent];
    }
    return path.reversed;
  }

  String _baseUrl(Object? value, Uri? location) {
    final server = _object(_list(value).firstOrNull);
    final variables = _object(server['variables']);
    final raw = (server['url']?.toString() ?? '/').replaceAllMapped(
      RegExp(r'\{([^{}]+)\}'),
      (match) =>
          _object(variables[match[1]])['default']?.toString() ?? match[0]!,
    );
    final uri = Uri.tryParse(raw);
    final base = uri != null && !uri.hasScheme && location != null
        ? location.resolveUri(uri).toString()
        : raw;
    return base.replaceFirst(RegExp(r'/+$'), '');
  }

  RequestData _request(
    String method,
    String path,
    String base,
    Map<Object?, Object?> pathItem,
    Map<Object?, Object?> operation,
    Map<Object?, Object?> document,
  ) {
    final parameters = <(String, String), Map<Object?, Object?>>{};
    for (final value in [
      ..._list(pathItem['parameters']),
      ..._list(operation['parameters']),
    ]) {
      final parameter = _resolve(value, document);
      final name = parameter['name'];
      final location = parameter['in'];
      if (name is String && location is String) {
        parameters[(location, name)] = parameter;
      }
    }

    final query = <Field>[];
    final headers = <Field>[];
    for (final entry in parameters.entries) {
      final (location, name) = entry.key;
      final sample = _sample(entry.value, document);
      final text = sample is Map<Object?, Object?> || sample is List<Object?>
          ? jsonEncode(sample)
          : sample?.toString() ?? '';
      switch (location) {
        case 'path' when sample != null:
          path = path.replaceAll('{$name}', Uri.encodeComponent(text));
        case 'query' when sample != null || entry.value['required'] == true:
          if (sample is List<Object?> &&
              entry.value['explode'] != false &&
              (entry.value['style'] ?? 'form') == 'form') {
            query.addAll(sample.map((item) => Field(name, item.toString())));
          } else {
            query.add(
              Field(name, sample is List<Object?> ? sample.join(',') : text),
            );
          }
        case 'header' when sample != null || entry.value['required'] == true:
          headers.add(
            Field(name, sample is List<Object?> ? sample.join(',') : text),
          );
      }
    }

    final requestBody = _resolve(operation['requestBody'], document);
    final body = _body(_object(requestBody['content']), document);
    if (body != null &&
        !headers.any((field) => field.name.toLowerCase() == 'content-type')) {
      headers.add(Field('Content-Type', body.mediaType));
    }

    return RequestData(
      method: method,
      url: '$base$path',
      params: query,
      headers: headers,
      body: body?.text ?? '',
      bodyMode: body?.mode ?? RequestBodyMode.raw,
      bodyFields: body?.fields ?? const [],
    );
  }

  _ImportedBody? _body(
    Map<Object?, Object?> content,
    Map<Object?, Object?> document,
  ) {
    final mediaTypes = content.keys.whereType<String>().toList();
    RequestBodyMode bodyMode(String mediaType) {
      final type = mediaType.split(';').first.trim().toLowerCase();
      return switch (type) {
        'application/json' => RequestBodyMode.json,
        _ when type.endsWith('+json') => RequestBodyMode.json,
        'application/x-www-form-urlencoded' => RequestBodyMode.urlEncoded,
        'multipart/form-data' => RequestBodyMode.formData,
        _ => RequestBodyMode.raw,
      };
    }

    final preferred = [
      ...mediaTypes.where((type) => bodyMode(type) == RequestBodyMode.json),
      for (final type in [
        'text/plain',
        'application/x-www-form-urlencoded',
        'multipart/form-data',
      ])
        if (content.containsKey(type)) type,
    ];
    _ImportedBody? generatedBody;
    _ImportedBody? emptyBody;
    for (final mediaType in {...preferred, ...mediaTypes}) {
      final mode = bodyMode(mediaType);
      final item = _resolve(content[mediaType], document);
      final example = _example(item, document);
      final plainText =
          mediaType.split(';').first.trim().toLowerCase() == 'text/plain';
      final canGenerate = mode != RequestBodyMode.raw || plainText;
      final schema = item['schema'];
      final value = example != null
          ? example.value
          : canGenerate
          ? _schemaSample(
              schema,
              document,
              Set<Map<Object?, Object?>>.identity(),
            )
          : _schemaExample(_resolve(schema, document));
      if (identical(value, _missing)) {
        if (canGenerate) emptyBody ??= _ImportedBody(mediaType, mode);
        continue;
      }
      final body = _encodeBody(
        mediaType,
        mode,
        value,
        serialized: example?.serialized ?? false,
        plainText: plainText,
      );
      if (body == null) continue;
      if (example != null) return body;
      generatedBody ??= body;
    }
    return generatedBody ?? emptyBody;
  }

  _ImportedBody? _encodeBody(
    String mediaType,
    RequestBodyMode mode,
    Object? value, {
    required bool serialized,
    required bool plainText,
  }) {
    if (serialized) {
      return _ImportedBody(
        mediaType,
        mode == RequestBodyMode.json ? mode : RequestBodyMode.raw,
        text: value as String,
      );
    }
    if (mode == RequestBodyMode.json) {
      return _ImportedBody(mediaType, mode, text: _prettyJson.convert(value));
    }
    if (mode.usesFields && value is Map<Object?, Object?>) {
      return _ImportedBody(
        mediaType,
        mode,
        fields: [
          for (final entry in value.entries)
            if (entry.key is String)
              for (final field
                  in entry.value is List<Object?>
                      ? entry.value as List<Object?>
                      : [entry.value])
                RequestBodyField(entry.key as String, _sampleText(field)),
        ],
      );
    }
    if (value is String || plainText) {
      return _ImportedBody(
        mediaType,
        RequestBodyMode.raw,
        text: _sampleText(value),
      );
    }
    return null;
  }

  ({Object? value, bool serialized})? _example(
    Map<Object?, Object?> item,
    Map<Object?, Object?> document,
  ) {
    if (item.containsKey('example')) {
      return (value: item['example'], serialized: false);
    }
    for (final entry in _object(item['examples']).values) {
      final example = _resolve(entry, document);
      if (example['serializedValue'] case final String value) {
        return (value: value, serialized: true);
      }
      for (final key in ['dataValue', 'value']) {
        if (example.containsKey(key)) {
          return (value: example[key], serialized: false);
        }
      }
    }
    return null;
  }

  Object? _schemaSample(
    Object? value,
    Map<Object?, Object?> document,
    Set<Map<Object?, Object?>> ancestors,
  ) {
    final schema = _resolve(value, document);
    if (schema.isEmpty ||
        schema['readOnly'] == true ||
        !ancestors.add(schema)) {
      return _missing;
    }
    try {
      final example = _schemaExample(schema);
      if (!identical(example, _missing)) return example;

      for (final key in ['oneOf', 'anyOf']) {
        for (final option in _list(schema[key])) {
          final sample = _schemaSample(option, document, ancestors);
          if (!identical(sample, _missing)) return sample;
        }
      }

      final properties = _object(schema['properties']);
      final combined = <String, Object?>{};
      var hasObject = false;
      for (final part in _list(schema['allOf'])) {
        final sample = _schemaSample(part, document, ancestors);
        if (sample is Map<Object?, Object?>) {
          hasObject = true;
          for (final entry in sample.entries) {
            if (entry.key is String) {
              combined[entry.key as String] = entry.value;
            }
          }
        }
      }
      for (final entry in properties.entries) {
        if (entry.key is! String) continue;
        final sample = _schemaSample(entry.value, document, ancestors);
        if (!identical(sample, _missing)) {
          combined[entry.key as String] = sample;
        }
      }
      final types = schema['type'];
      final type = types is List<Object?>
          ? types.where((type) => type != 'null').firstOrNull ??
                types.firstOrNull
          : types;
      if (hasObject || properties.isNotEmpty || type == 'object') {
        return combined;
      }
      if (type == 'array' || schema.containsKey('items')) {
        final item = _schemaSample(schema['items'], document, ancestors);
        return identical(item, _missing) || schema['maxItems'] == 0
            ? []
            : [item];
      }
      return switch (type) {
        'string' => 'string',
        'integer' || 'number' => 0,
        'boolean' => false,
        'null' => null,
        _ => _missing,
      };
    } finally {
      ancestors.remove(schema);
    }
  }

  Object? _schemaExample(Map<Object?, Object?> schema) {
    if (schema.containsKey('example')) return schema['example'];
    final examples = _list(schema['examples']);
    if (examples.isNotEmpty) return examples.first;
    if (schema.containsKey('const')) return schema['const'];
    if (schema.containsKey('default')) return schema['default'];
    final values = _list(schema['enum']);
    if (values.isNotEmpty) return values.first;
    return _missing;
  }

  String _sampleText(Object? value) =>
      value is String ? value : jsonEncode(value);

  Object? _sample(Map<Object?, Object?> item, Map<Object?, Object?> document) {
    final example = _object(item['examples']).values.firstOrNull;
    final schema = _resolve(item['schema'], document);
    return item['example'] ??
        _resolve(example, document)['value'] ??
        schema['example'] ??
        _list(schema['examples']).firstOrNull ??
        schema['default'] ??
        _list(schema['enum']).firstOrNull;
  }

  Map<Object?, Object?> _resolve(
    Object? value,
    Map<Object?, Object?> document,
  ) {
    final visited = <String>{};
    var object = _object(value);
    var reference = object[r'$ref'];
    while (reference is String) {
      if (!reference.startsWith('#/') || !visited.add(reference)) {
        return const {};
      }
      Object? selected = document;
      for (final token in reference.substring(2).split('/')) {
        final key = Uri.decodeComponent(
          token,
        ).replaceAll('~1', '/').replaceAll('~0', '~');
        selected = _object(selected)[key];
      }
      object = _object(selected);
      reference = object[r'$ref'];
    }
    return object;
  }

  Map<Object?, Object?> _object(Object? value) =>
      value is Map<Object?, Object?> ? value : const {};
  List<Object?> _list(Object? value) =>
      value is List<Object?> ? value : const [];
}

class _ImportedBody {
  const _ImportedBody(
    this.mediaType,
    this.mode, {
    this.text = '',
    this.fields = const [],
  });

  final String mediaType;
  final RequestBodyMode mode;
  final String text;
  final List<RequestBodyField> fields;
}

class _OpenApiFolder {
  final requests = <ImportedRequest>[];
  final children = <String, _OpenApiFolder>{};

  ImportedCollection toCollection(String name) => ImportedCollection(
    name,
    requests,
    folders: children.entries.map(
      (entry) => entry.value.toCollection(entry.key),
    ),
  );
}
