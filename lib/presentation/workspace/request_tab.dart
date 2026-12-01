import 'package:flutter/widgets.dart';

import '../../application/request_transport.dart';
import '../../domain/request_data.dart';
import '../../domain/response_data.dart';
import 'field_editor.dart';
import 'workspace_tab.dart';

class RequestTab implements WorkspaceTab {
  RequestTab(
    RequestData data, {
    this.savedId,
    this.name,
    this.historyCollectionId,
  }) : method = data.method,
       url = TextEditingController(text: data.url),
       body = TextEditingController(text: data.body),
       params = data.params.map(FieldEditor.new).toList(),
       headers = data.headers.map(FieldEditor.new).toList();

  String method;
  String? savedId;
  String? name;
  final String? historyCollectionId;
  final TextEditingController url;
  final TextEditingController body;
  final List<FieldEditor> params;
  final List<FieldEditor> headers;
  @override
  bool dirty = false;
  bool copied = false;
  int requestSection = 0;
  int responseSection = 0;
  bool showResponse = false;
  RequestOperation? operation;
  ResponseData? response;
  String? error;

  @override
  String get title {
    if (name != null) return name!;
    final uri = Uri.tryParse(url.text.trim());
    return uri == null || uri.host.isEmpty
        ? 'Untitled'
        : uri.path.isEmpty || uri.path == '/'
        ? uri.host
        : uri.path;
  }

  RequestData get data => RequestData(
    method: method,
    url: url.text,
    params: params.map((field) => field.data).toList(),
    headers: headers.map((field) => field.data).toList(),
    body: body.text,
  );

  void dispose() {
    operation?.cancel();
    url.dispose();
    body.dispose();
    for (final field in [...params, ...headers]) {
      field.dispose();
    }
  }
}
