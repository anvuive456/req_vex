import 'dart:convert';

import '../../application/collection_import/collection_import.dart';
import '../../domain/field.dart';
import '../../domain/request_data.dart';

class OpenApiCollectionDecoder {
  const OpenApiCollectionDecoder();

  ImportedCollection decode(Object? document, {Uri? location}) {
    if (document is! Map ||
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
    for (final tag in _list(document['tags']).whereType<Map>()) {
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
    Map pathItem,
    Map operation,
    Map document,
  ) {
    final parameters = <(String, String), Map>{};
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
      final text = sample is Map || sample is List
          ? jsonEncode(sample)
          : sample?.toString() ?? '';
      switch (location) {
        case 'path' when sample != null:
          path = path.replaceAll('{$name}', Uri.encodeComponent(text));
        case 'query' when sample != null || entry.value['required'] == true:
          if (sample is List &&
              entry.value['explode'] != false &&
              (entry.value['style'] ?? 'form') == 'form') {
            query.addAll(sample.map((item) => Field(name, item.toString())));
          } else {
            query.add(Field(name, sample is List ? sample.join(',') : text));
          }
        case 'header' when sample != null || entry.value['required'] == true:
          headers.add(Field(name, sample is List ? sample.join(',') : text));
      }
    }

    final requestBody = _resolve(operation['requestBody'], document);
    final content = _object(requestBody['content']);
    final mediaType =
        content.keys
            .whereType<String>()
            .where(
              (type) => type == 'application/json' || type.endsWith('+json'),
            )
            .firstOrNull ??
        (content.containsKey('text/plain') ? 'text/plain' : null);
    var body = '';
    if (mediaType != null) {
      final sample = _sample(_object(content[mediaType]), document);
      if (sample != null) {
        body = mediaType == 'text/plain'
            ? sample.toString()
            : jsonEncode(sample);
      }
      if (!headers.any((field) => field.name.toLowerCase() == 'content-type')) {
        headers.add(Field('Content-Type', mediaType));
      }
    }

    return RequestData(
      method: method,
      url: '$base$path',
      params: query,
      headers: headers,
      body: body,
      bodyMode: mediaType != null && mediaType != 'text/plain'
          ? RequestBodyMode.json
          : RequestBodyMode.raw,
    );
  }

  Object? _sample(Map item, Map document) {
    final example = _object(item['examples']).values.firstOrNull;
    final schema = _resolve(item['schema'], document);
    return item['example'] ??
        _resolve(example, document)['value'] ??
        schema['example'] ??
        _list(schema['examples']).firstOrNull ??
        schema['default'] ??
        _list(schema['enum']).firstOrNull;
  }

  Map _resolve(Object? value, Map document) {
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

  Map _object(Object? value) => value is Map ? value : const {};
  List _list(Object? value) => value is List ? value : const [];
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
