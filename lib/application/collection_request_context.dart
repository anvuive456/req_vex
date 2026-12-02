import 'dart:convert';

import '../domain/collection_settings.dart';
import '../domain/field.dart';
import '../domain/request_collection.dart';
import '../domain/request_data.dart';
import 'json_request_body.dart';

typedef RequestVariables = ({
  Map<String, String> values,
  Set<String> environmentNames,
});

class CollectionRequestContext {
  static final placeholder = RegExp(r'\{\{\s*([\w.-]+)\s*\}\}');

  static Map<String, String> variablesFor(List<RequestCollection> path) =>
      variableContextFor(path).values;

  static RequestVariables variableContextFor(List<RequestCollection> path) {
    final values = <String, String>{};
    final environmentNames = <String>{};
    for (final node in path) {
      final settings = node.settings;
      values.addAll(settings.variables);
      environmentNames.removeAll(settings.variables.keys);
      final environment = settings.environments[settings.activeEnvironment];
      if (environment == null) continue;
      values.addAll(environment);
      environmentNames.addAll(environment.keys);
    }
    return (values: values, environmentNames: environmentNames);
  }

  static RequestData resolve(
    RequestData request,
    List<RequestCollection> path,
  ) {
    var auth = const CollectionAuth();
    final variables = variablesFor(path);
    for (final node in path) {
      final settings = node.settings;
      if (settings.auth.type != CollectionAuthType.inherit) {
        auth = settings.auth;
      }
    }

    String resolve(String text, [Set<String> chain = const {}]) =>
        text.replaceAllMapped(placeholder, (match) {
          final name = match[1]!;
          final value = variables[name];
          if (value == null) {
            throw _UndefinedVariable(name);
          }
          if (chain.contains(name) || chain.length >= 64) {
            throw FormatException('Check the variable references for "$name".');
          }
          return resolve(value, {...chain, name});
        });

    List<Field> fields(List<Field> source) => [
      for (final field in source.where((field) => field.enabled))
        Field(resolve(field.name), resolve(field.value)),
    ];

    final url = resolve(request.url);
    final headers = fields(request.headers);
    final params = fields(request.params);
    String? credential(String input, {bool allowEmpty = false}) {
      try {
        final value = resolve(input);
        return allowEmpty || value.trim().isNotEmpty ? value : null;
      } on _UndefinedVariable {
        return null;
      }
    }

    bool hasHeader(String key) => headers.any(
      (field) => field.name.trim().toLowerCase() == key.toLowerCase(),
    );

    switch (auth.type) {
      case CollectionAuthType.inherit || CollectionAuthType.none:
        break;
      case CollectionAuthType.bearer:
        if (hasHeader('Authorization')) break;
        final token = credential(auth.value);
        if (token != null) headers.add(Field('Authorization', 'Bearer $token'));
      case CollectionAuthType.basic:
        if (!hasHeader('Authorization')) {
          final user = credential(auth.key);
          if (user == null) break;
          final password = credential(auth.value, allowEmpty: true);
          if (password == null) break;
          final encoded = base64Encode(utf8.encode('$user:$password'));
          headers.add(Field('Authorization', 'Basic $encoded'));
        }
      case CollectionAuthType.apiKeyHeader:
        final key = credential(auth.key)?.trim();
        if (key == null || hasHeader(key)) break;
        final value = credential(auth.value);
        if (value != null) headers.add(Field(key, value));
      case CollectionAuthType.apiKeyQuery:
        final key = credential(auth.key)?.trim();
        if (key == null ||
            params.any((item) => item.name == key) ||
            (Uri.tryParse(url)?.queryParameters.containsKey(key) ?? false)) {
          break;
        }
        final value = credential(auth.value);
        if (value != null) params.add(Field(key, value));
    }

    return RequestData(
      method: request.method,
      url: url,
      params: params,
      headers: headers,
      body: switch (request.bodyMode) {
        RequestBodyMode.json => resolve(
          JsonRequestBody.withoutComments(request.body),
        ),
        RequestBodyMode.raw => resolve(request.body),
        _ => '',
      },
      script: request.script,
      bodyMode: request.bodyMode,
      bodyFields: [
        if (request.bodyMode.usesFields)
          for (final field in request.bodyFields.where(
            (field) => field.enabled,
          ))
            if (request.bodyMode == RequestBodyMode.formData ||
                field.type == RequestBodyFieldType.text)
              RequestBodyField(
                resolve(field.name),
                field.type == RequestBodyFieldType.text
                    ? resolve(field.value)
                    : field.value,
                type: field.type,
                filePath: field.filePath,
              ),
      ],
    );
  }
}

class _UndefinedVariable extends FormatException {
  _UndefinedVariable(String name) : super('Variable "$name" is undefined.');
}
