import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../application/request_script.dart';
import '../domain/field.dart';
import '../domain/request_data.dart';
import '../domain/response_data.dart';

class WebViewRequestScriptRunner implements RequestScriptRunner {
  const WebViewRequestScriptRunner();

  @override
  RequestScriptSession open(void Function(String) onLog) =>
      _ScriptSession(onLog);
}

class _ScriptSession implements RequestScriptSession {
  _ScriptSession(this._onLog);

  static const _bridgeTimeout = Duration(seconds: 6);
  final void Function(String) _onLog;
  final _closed = Completer<void>();
  HeadlessInAppWebView? _view;
  Future<void>? _launch;
  InAppWebViewController? _controller;
  bool _hasAfterResponse = false;

  Future<T> _whileOpen<T>(Future<T> future) => Future.any([
    future,
    _closed.future.then<T>(
      (_) => throw const FormatException('Script canceled.'),
    ),
  ]);

  Future<InAppWebViewController> _openView() async {
    final html = await rootBundle.loadString('assets/script/runtime.html');
    if (_closed.isCompleted) throw const FormatException('Script canceled.');

    final ready = Completer<InAppWebViewController>();
    final view = HeadlessInAppWebView(
      initialData: InAppWebViewInitialData(data: html),
      initialSettings: InAppWebViewSettings(
        javaScriptCanOpenWindowsAutomatically: false,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
        incognito: true,
      ),
      onLoadStop: (controller, _) {
        if (!ready.isCompleted) ready.complete(controller);
      },
    );
    _view = view;
    await (_launch = view.run().timeout(_bridgeTimeout));
    return ready.future.timeout(_bridgeTimeout);
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> input) async {
    try {
      final controller =
          _controller ?? await _whileOpen<InAppWebViewController>(_openView());
      _controller = controller;
      if (_closed.isCompleted) throw const FormatException('Script canceled.');
      final result = await _whileOpen(
        controller
            .callAsyncJavaScript(
              functionBody: 'return await window.runRequestScript(input);',
              arguments: {'input': input},
            )
            .timeout(_bridgeTimeout),
      );
      if (result?.error != null) {
        throw FormatException(result!.error.toString());
      }
      final raw = result?.value;
      if (raw is! String) {
        throw const FormatException('Script returned no result.');
      }
      final resultMap = jsonDecode(raw) as Map<String, dynamic>;
      if (resultMap['logs'] case final List logs) {
        for (final line in logs.whereType<String>()) {
          _onLog(line);
        }
      }
      if (resultMap['error'] case final String error) {
        throw FormatException(error);
      }
      return resultMap;
    } on TimeoutException {
      throw const FormatException('The script runtime did not respond.');
    } on MissingPluginException {
      throw const FormatException('The script runtime is unavailable.');
    } on PlatformException catch (error) {
      throw FormatException(
        error.message ?? 'Could not start the script runtime.',
      );
    }
  }

  @override
  Future<RequestData> prepare(
    RequestData request,
    Map<String, String> variables,
  ) async {
    final result = await _invoke({
      'phase': 'before',
      'source': request.script,
      'variables': variables,
      'request': {
        'method': request.method,
        'url': request.url,
        'headers': _encodeFields(request.headers),
        'params': _encodeFields(request.params),
        'body': request.body,
        'bodyMode': request.bodyMode.name,
      },
    });
    _hasAfterResponse = result['afterResponse'] == true;
    final values = result['request'];
    if (values is! Map ||
        values['method'] is! String ||
        values['url'] is! String ||
        values['body'] is! String) {
      throw const FormatException(
        'Request method, URL and body must be strings.',
      );
    }
    final method = (values['method'] as String).trim().toUpperCase();
    if (method.isEmpty) {
      throw const FormatException('Request method must not be empty.');
    }
    return RequestData(
      method: method,
      url: values['url'] as String,
      headers: _decodeFields(values['headers'], 'headers'),
      params: _decodeFields(values['params'], 'params'),
      body: values['body'] as String,
      script: request.script,
      bodyMode: request.bodyMode,
      bodyFields: request.bodyFields,
    );
  }

  @override
  Future<void> finish(ResponseData response) async {
    if (!_hasAfterResponse) return;
    await _invoke({
      'phase': 'after',
      'response': {
        'status': response.status,
        'headers': _encodeFields(response.headers),
        'body': response.rawBody,
        'truncated': response.truncated,
      },
    });
  }

  @override
  void close() {
    if (_closed.isCompleted) return;
    _closed.complete();
    final view = _view;
    if (view != null) unawaited(_disposeView(view));
  }

  Future<void> _disposeView(HeadlessInAppWebView view) async {
    try {
      await _launch;
    } catch (_) {
      // The native view may have been partially created.
    }
    try {
      await view.dispose();
    } on PlatformException {
      // The native view may already have been closed.
    } on MissingPluginException {
      // No native view was created.
    }
  }

  List<List<String>> _encodeFields(List<Field> fields) => [
    for (final field in fields) [field.name, field.value],
  ];

  List<Field> _decodeFields(Object? fields, String name) {
    if (fields is List) {
      final decoded = <Field>[];
      for (final entry in fields) {
        if (entry case [final String key, final String value]) {
          decoded.add(Field(key, value));
        } else {
          break;
        }
      }
      if (decoded.length == fields.length) return decoded;
    }
    throw FormatException(
      'Request $name must be an array of [name, value] strings.',
    );
  }
}
