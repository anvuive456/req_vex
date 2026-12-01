enum CollectionAuthType {
  inherit,
  none,
  bearer,
  basic,
  apiKeyHeader,
  apiKeyQuery,
}

class CollectionAuth {
  const CollectionAuth({
    this.type = CollectionAuthType.inherit,
    this.key = '',
    this.value = '',
  });

  final CollectionAuthType type;
  final String key;
  final String value;
}

class CollectionSettings {
  const CollectionSettings({
    this.description = '',
    this.variables = const {},
    this.environments = const {},
    this.activeEnvironment,
    this.auth = const CollectionAuth(),
  });

  final String description;
  final Map<String, String> variables;
  final Map<String, Map<String, String>> environments;
  final String? activeEnvironment;
  final CollectionAuth auth;
}
