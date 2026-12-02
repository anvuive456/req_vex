import 'dart:convert';

import '../application/workspace_snapshot.dart';
import '../domain/collection_settings.dart';
import '../domain/field.dart';
import '../domain/history_entry.dart';
import '../domain/request_collection.dart';
import '../domain/request_data.dart';
import '../domain/saved_request.dart';

class WorkspaceJsonCodec {
  const WorkspaceJsonCodec();

  WorkspaceSnapshot decode(String contents) {
    final json = jsonDecode(contents) as Map<String, dynamic>;
    return WorkspaceSnapshot(
      collections: _objects(json['collections']).map(_collection),
      history: _objects(json['history']).map(
        (entry) => HistoryEntry(
          _request(entry['request'] as Map<String, dynamic>),
          DateTime.parse(entry['at'] as String),
          entry['status'] as int?,
          collectionId: entry['collectionId'] as String?,
        ),
      ),
    );
  }

  String encode(WorkspaceSnapshot snapshot) => jsonEncode({
    'collections': snapshot.collections.map(_collectionJson).toList(),
    'history': [
      for (final entry in snapshot.history)
        {
          'request': _requestJson(entry.request),
          'at': entry.at.toIso8601String(),
          'status': entry.status,
          if (entry.collectionId != null) 'collectionId': entry.collectionId,
        },
    ],
  });

  RequestCollection _collection(Map<String, dynamic> entry) =>
      RequestCollection(
        entry['id'] as String,
        entry['name'] as String,
        _objects(entry['requests']).map(
          (item) => SavedRequest(
            item['id'] as String,
            item['name'] as String,
            _request(item['request'] as Map<String, dynamic>),
          ),
        ),
        _objects(entry['folders'] ?? const []).map(_collection),
        _settings(entry['settings'] as Map<String, dynamic>?),
      );

  Map<String, dynamic> _collectionJson(RequestCollection collection) => {
    'id': collection.id,
    'name': collection.name,
    'requests': [
      for (final item in collection.requests)
        {
          'id': item.id,
          'name': item.name,
          'request': _requestJson(item.request),
        },
    ],
    if (collection.folders.isNotEmpty)
      'folders': collection.folders.map(_collectionJson).toList(),
    if (_hasSettings(collection.settings))
      'settings': _settingsJson(collection.settings),
  };

  CollectionSettings _settings(Map<String, dynamic>? json) {
    if (json == null) return const CollectionSettings();
    final auth = (json['auth'] as Map<String, dynamic>?) ?? const {};
    final environments =
        (json['environments'] as Map<String, dynamic>?) ?? const {};
    return CollectionSettings(
      description: json['description'] as String? ?? '',
      variables: _variables(json['variables']),
      environments: Map.unmodifiable(
        environments.map(
          (name, variables) => MapEntry(name, _variables(variables)),
        ),
      ),
      activeEnvironment: json['activeEnvironment'] as String?,
      auth: CollectionAuth(
        type:
            CollectionAuthType.values
                .where((type) => type.name == auth['type'])
                .firstOrNull ??
            CollectionAuthType.inherit,
        key: auth['key'] as String? ?? '',
        value: auth['value'] as String? ?? '',
      ),
    );
  }

  Map<String, String> _variables(Object? value) => Map.unmodifiable(
    (value as Map<String, dynamic>?)?.cast<String, String>() ?? const {},
  );

  bool _hasSettings(CollectionSettings settings) =>
      settings.description.isNotEmpty ||
      settings.variables.isNotEmpty ||
      settings.environments.isNotEmpty ||
      settings.auth.type != CollectionAuthType.inherit;

  Map<String, dynamic> _settingsJson(CollectionSettings settings) => {
    'description': settings.description,
    'variables': settings.variables,
    'environments': settings.environments,
    'activeEnvironment': settings.activeEnvironment,
    'auth': {
      'type': settings.auth.type.name,
      'key': settings.auth.key,
      'value': settings.auth.value,
    },
  };

  Iterable<Map<String, dynamic>> _objects(Object? value) =>
      (value as List).cast<Map<String, dynamic>>();

  RequestData _request(Map<String, dynamic> json) => RequestData(
    method: json['method'] as String,
    url: json['url'] as String,
    params: _fields(json['params'] as List),
    headers: _fields(json['headers'] as List),
    script: json['script'] as String? ?? '',
    body: json['body'] as String,
    bodyMode:
        RequestBodyMode.values
            .where((mode) => mode.name == json['bodyMode'])
            .firstOrNull ??
        RequestBodyMode.raw,
    bodyFields: [
      for (final row
          in (json['bodyFields'] as List<Object?>? ?? const [])
              .cast<List<Object?>>())
        RequestBodyField(
          row[0] as String,
          row[1] as String,
          type: row.length > 2 && row[2] == RequestBodyFieldType.file.name
              ? RequestBodyFieldType.file
              : RequestBodyFieldType.text,
          enabled: row.length < 5 || row[4] != false,
          filePath: row.length > 3 ? row[3] as String : '',
        ),
    ],
  );

  List<Field> _fields(List<dynamic> values) => [
    for (final row in values.cast<List<dynamic>>())
      Field(
        row[0] as String,
        row[1] as String,
        enabled: row.length < 3 || row[2] != false,
      ),
  ];

  Map<String, dynamic> _requestJson(RequestData request) => {
    'method': request.method,
    'url': request.url,
    'params': _fieldJson(request.params),
    'headers': _fieldJson(request.headers),
    'body': request.body,
    if (request.script.isNotEmpty) 'script': request.script,
    if (request.bodyMode != RequestBodyMode.raw)
      'bodyMode': request.bodyMode.name,
    if (request.bodyFields.isNotEmpty)
      'bodyFields': [
        for (final field in request.bodyFields)
          [
            field.name,
            field.value,
            if (field.type == RequestBodyFieldType.file ||
                field.filePath.isNotEmpty ||
                !field.enabled) ...[
              field.type.name,
              field.filePath,
              if (!field.enabled) false,
            ],
          ],
      ],
  };

  List<List<Object>> _fieldJson(List<Field> fields) => [
    for (final field in fields)
      [field.name, field.value, if (!field.enabled) false],
  ];
}
