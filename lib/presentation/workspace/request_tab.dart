import 'package:flutter/widgets.dart';

import '../../application/request_transport.dart';
import '../../domain/request_data.dart';
import '../../domain/response_data.dart';
import 'field_editor.dart';
import 'request_text_controller.dart';
import 'response_body_format.dart';
import 'workspace_tab.dart';

class RequestTab implements WorkspaceTab {
  RequestTab(
    RequestData data, {
    this.savedId,
    this.name,
    this.historyCollectionId,
  }) : method = data.method,
       url = RequestTextController(data.url),
       script = TextEditingController(text: data.script),
       body = RequestTextController(data.body),
       requestBodyMode = data.bodyMode,
       bodyFields = data.bodyFields.map(RequestBodyFieldEditor.new).toList(),
       params = data.params.map(FieldEditor.request).toList(),
       headers = data.headers.map(FieldEditor.request).toList() {
    ensureInputRows();
  }

  String method;
  String? savedId;
  String? name;
  final String? historyCollectionId;
  final RequestTextController url;
  final RequestTextController body;
  final TextEditingController script;
  final scriptOutput = <String>[];
  RequestBodyMode requestBodyMode;

  final List<RequestBodyFieldEditor> bodyFields;
  final List<FieldEditor> params;
  final List<FieldEditor> headers;
  @override
  bool dirty = false;
  int requestSection = 0;
  int responseSection = 0;
  ResponseBodyFormat? responseBodyFormat;

  ResponseBodyFormat get bodyFormat =>
      responseBodyFormat ??
      (response == null
          ? ResponseBodyFormat.raw
          : ResponseBodyFormat.initial(response!));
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
    params: params
        .where((field) => field.hasContent)
        .map((field) => field.data)
        .toList(),
    headers: headers
        .where((field) => field.hasContent)
        .map((field) => field.data)
        .toList(),
    body: body.text,
    script: script.text,
    bodyMode: requestBodyMode,
    bodyFields: bodyFields
        .where((field) => field.hasContent)
        .map((field) => field.data)
        .toList(),
  );

  void ensureInputRows() {
    for (final fields in [params, headers]) {
      if (fields.isEmpty || fields.last.hasContent) {
        fields.add(FieldEditor.request());
      }
    }
    if (bodyFields.isEmpty || bodyFields.last.hasContent) {
      bodyFields.add(RequestBodyFieldEditor());
    }
  }

  void applyCurl(RequestData request) {
    method = request.method;
    body.text = request.body;
    requestBodyMode = request.bodyMode;
    for (final field in [...params, ...headers, ...bodyFields]) {
      field.dispose();
    }
    params
      ..clear()
      ..addAll(request.params.map(FieldEditor.request));
    headers
      ..clear()
      ..addAll(request.headers.map(FieldEditor.request));
    bodyFields
      ..clear()
      ..addAll(request.bodyFields.map(RequestBodyFieldEditor.new));
    ensureInputRows();
  }

  void dispose() {
    operation?.cancel();
    url.dispose();
    body.dispose();
    script.dispose();
    for (final field in [...params, ...headers, ...bodyFields]) {
      field.dispose();
    }
  }
}
