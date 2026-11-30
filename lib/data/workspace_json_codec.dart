import 'dart:convert';

import '../application/workspace_snapshot.dart';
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
      collections: _objects(json['collections']).map(
        (entry) => RequestCollection(
          entry['id'] as String,
          entry['name'] as String,
          _objects(entry['requests']).map(
            (item) => SavedRequest(
              item['id'] as String,
              item['name'] as String,
              _request(item['request'] as Map<String, dynamic>),
            ),
          ),
        ),
      ),
      history: _objects(json['history']).map(
        (entry) => HistoryEntry(
          _request(entry['request'] as Map<String, dynamic>),
          DateTime.parse(entry['at'] as String),
          entry['status'] as int?,
        ),
      ),
    );
  }

  String encode(WorkspaceSnapshot snapshot) => jsonEncode({
    'collections': [
      for (final collection in snapshot.collections)
        {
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
        },
    ],
    'history': [
      for (final entry in snapshot.history)
        {
          'request': _requestJson(entry.request),
          'at': entry.at.toIso8601String(),
          'status': entry.status,
        },
    ],
  });

  Iterable<Map<String, dynamic>> _objects(Object? value) =>
      (value as List).cast<Map<String, dynamic>>();

  RequestData _request(Map<String, dynamic> json) => RequestData(
    method: json['method'] as String,
    url: json['url'] as String,
    params: _fields(json['params'] as List),
    headers: _fields(json['headers'] as List),
    body: json['body'] as String,
  );

  List<Field> _fields(List<dynamic> values) => [
    for (final row in values.cast<List<dynamic>>())
      Field(row[0] as String, row[1] as String),
  ];

  Map<String, dynamic> _requestJson(RequestData request) => {
    'method': request.method,
    'url': request.url,
    'params': _fieldJson(request.params),
    'headers': _fieldJson(request.headers),
    'body': request.body,
  };

  List<List<String>> _fieldJson(List<Field> fields) => [
    for (final field in fields) [field.name, field.value],
  ];
}
