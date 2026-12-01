import 'dart:convert';

import '../domain/collection_settings.dart';
import '../domain/field.dart';
import '../domain/request_collection.dart';
import '../domain/request_data.dart';

class CollectionRequestContext {
  static final _placeholder = RegExp(r'\{\{\s*([\w.-]+)\s*\}\}');

  static RequestData resolve(
    RequestData request,
    List<RequestCollection> path,
  ) {
    var auth = const CollectionAuth();
    final variables = <String, String>{};
    for (final node in path) {
      final settings = node.settings;
      variables.addAll(settings.variables);
      variables.addAll(settings.environments[settings.activeEnvironment] ?? {});
      if (settings.auth.type != CollectionAuthType.inherit) {
        auth = settings.auth;
      }
    }

    String resolve(String text, [Set<String> chain = const {}]) =>
        text.replaceAllMapped(_placeholder, (match) {
          final name = match[1]!;
          final value = variables[name];
          if (value == null) {
            throw FormatException('Variable "$name" is undefined.');
          }
          if (chain.contains(name) || chain.length >= 64) {
            throw FormatException('Check the variable references for "$name".');
          }
          return resolve(value, {...chain, name});
        });

    List<Field> fields(List<Field> source) => [
      for (final field in source)
        Field(resolve(field.name), resolve(field.value)),
    ];

    final url = resolve(request.url);
    final headers = fields(request.headers);
    final params = fields(request.params);
    String credential(String input) {
      final value = resolve(input);
      if (value.trim().isEmpty) {
        throw const FormatException(
          'Complete the inherited authorization settings.',
        );
      }
      return value;
    }

    bool hasHeader(String key) => headers.any(
      (field) => field.name.trim().toLowerCase() == key.toLowerCase(),
    );

    switch (auth.type) {
      case CollectionAuthType.inherit || CollectionAuthType.none:
        break;
      case CollectionAuthType.bearer:
        if (!hasHeader('Authorization')) {
          headers.add(
            Field('Authorization', 'Bearer ${credential(auth.value)}'),
          );
        }
      case CollectionAuthType.basic:
        if (!hasHeader('Authorization')) {
          final user = credential(auth.key);
          final password = resolve(auth.value);
          final encoded = base64Encode(utf8.encode('$user:$password'));
          headers.add(Field('Authorization', 'Basic $encoded'));
        }
      case CollectionAuthType.apiKeyHeader:
        final key = credential(auth.key).trim();
        if (!hasHeader(key)) headers.add(Field(key, credential(auth.value)));
      case CollectionAuthType.apiKeyQuery:
        final key = credential(auth.key).trim();
        if (!params.any((item) => item.name == key) &&
            !(Uri.tryParse(url)?.queryParameters.containsKey(key) ?? false)) {
          params.add(Field(key, credential(auth.value)));
        }
    }

    return RequestData(
      method: request.method,
      url: url,
      params: params,
      headers: headers,
      body: resolve(request.body),
    );
  }
}
