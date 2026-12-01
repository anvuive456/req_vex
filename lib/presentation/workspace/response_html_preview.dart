import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'empty_panel.dart';
import 'windows_webview_scroll.dart';

class ResponseHtmlPreview extends StatefulWidget {
  const ResponseHtmlPreview({super.key, required this.html, this.sourceUri});

  final String html;
  final Uri? sourceUri;

  @override
  State<ResponseHtmlPreview> createState() => _ResponseHtmlPreviewState();
}

class _ResponseHtmlPreviewState extends State<ResponseHtmlPreview> {
  late final _windowsRuntime = Future.sync(
    WebViewEnvironment.getAvailableVersion,
  );
  bool _failed = false;
  InAppWebViewController? _controller;

  String? _httpOrigin(Uri? uri) =>
      uri != null &&
          uri.host.isNotEmpty &&
          (uri.scheme == 'http' || uri.scheme == 'https')
      ? uri.origin
      : null;

  String get _previewDocument {
    final source = widget.sourceUri;
    final origin = _httpOrigin(source);
    final baseElement = origin == null
        ? ''
        : '<base href="${const HtmlEscape(HtmlEscapeMode.attribute).convert('$origin${source!.path}')}">';
    final basePolicy = origin ?? "'none'";
    final imagePolicy = origin == null ? 'data:' : 'data: $origin';
    // Place the policy before the response so it applies to all of its markup.
    return '''
<!doctype html>
<meta charset="utf-8">
<meta http-equiv="x-dns-prefetch-control" content="off">
<meta name="referrer" content="no-referrer">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src $imagePolicy; media-src data:; font-src data:; style-src 'unsafe-inline' data:; base-uri $basePolicy; form-action 'none'">
$baseElement
${widget.html}
''';
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const EmptyPanel(
        title: 'Could not render HTML',
        detail: 'Select Raw to inspect the response source',
      );
    }
    if (Platform.isWindows) {
      return FutureBuilder<String?>(
        future: _windowsRuntime,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const EmptyPanel(
              title: 'Opening HTML preview',
              detail: 'Starting WebView2',
            );
          }
          if (snapshot.data?.isNotEmpty != true) {
            return const EmptyPanel(
              title: 'WebView2 is unavailable',
              detail:
                  'Install the Microsoft Edge WebView2 Runtime to preview HTML',
            );
          }
          return WindowsWebViewScroll(
            onScroll: (position, delta) => unawaited(_scroll(position, delta)),
            child: _webView(),
          );
        },
      );
    }
    return _webView();
  }

  Future<void> _scroll(Offset position, Offset delta) async {
    if (delta == Offset.zero) return;
    final keyboard = HardwareKeyboard.instance;
    final modifiers =
        (keyboard.isAltPressed ? 1 : 0) |
        (keyboard.isControlPressed ? 2 : 0) |
        (keyboard.isMetaPressed ? 4 : 0) |
        (keyboard.isShiftPressed ? 8 : 0);
    try {
      await _controller?.callDevToolsProtocolMethod(
        methodName: 'Input.dispatchMouseEvent',
        parameters: {
          'type': 'mouseWheel',
          'x': position.dx,
          'y': position.dy,
          'deltaX': delta.dx,
          'deltaY': delta.dy,
          'modifiers': modifiers,
        },
      );
    } on PlatformException catch (error) {
      if (mounted) debugPrint('Could not scroll HTML preview: ${error.code}');
    }
  }

  Widget _webView() => InAppWebView(
    initialData: InAppWebViewInitialData(data: _previewDocument),
    initialSettings: InAppWebViewSettings(
      javaScriptEnabled: false,
      incognito: true,
      useShouldOverrideUrlLoading: true,
      useShouldInterceptRequest: Platform.isWindows,
      isInspectable: false,
      allowFileAccess: false,
    ),
    onWebViewCreated: (controller) => _controller = controller,
    shouldOverrideUrlLoading: (_, navigation) async =>
        navigation.request.url?.toString() == 'about:blank'
        ? NavigationActionPolicy.ALLOW
        : NavigationActionPolicy.CANCEL,
    onCreateWindow: (_, _) async => false,
    shouldInterceptRequest: (_, request) async {
      final scheme = request.url.scheme;
      if (scheme == 'about' || scheme == 'data') return null;
      final origin = _httpOrigin(widget.sourceUri);
      if (origin != null &&
          _httpOrigin(request.url) == origin &&
          request.method?.toUpperCase() == 'GET') {
        return null;
      }
      return WebResourceResponse(
        statusCode: 403,
        reasonPhrase: 'Blocked in response preview',
      );
    },
    onReceivedError: (_, request, _) {
      if (mounted && request.isForMainFrame != false) {
        setState(() => _failed = true);
      }
    },
  );
}
