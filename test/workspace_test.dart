import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:req_vex/application/collection_request_context.dart';
import 'package:req_vex/application/request_failure.dart';
import 'package:req_vex/application/request_failure_kind.dart';
import 'package:req_vex/data/io_request_transport.dart';
import 'package:req_vex/data/json_workspace_repository.dart';
import 'package:req_vex/domain/field.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/domain/response_data.dart';
import 'package:req_vex/main.dart';
import 'package:req_vex/presentation/controls/code_text_field.dart';
import 'package:req_vex/presentation/controls/syntax_editor.dart';
import 'package:req_vex/presentation/controls/vex_button.dart';
import 'package:req_vex/presentation/controls/vex_input.dart';
import 'package:req_vex/presentation/theme/code_editor_theme.dart';
import 'package:req_vex/presentation/theme/vex_theme.dart';
import 'package:req_vex/presentation/workspace/field_table.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';
import 'package:req_vex/presentation/workspace/request_tab.dart';
import 'package:req_vex/presentation/workspace/response_html_preview.dart';
import 'package:req_vex/presentation/workspace/response_panel.dart';
import 'package:req_vex/presentation/workspace/splitter.dart';
import 'package:req_vex/presentation/workspace/windows_webview_scroll.dart';
import 'package:req_vex/presentation/workspace/workspace_footer.dart';
import 'package:req_vex/presentation/workspace/workspace_sidebar.dart';

Finder button(String label) => find.byWidgetPredicate(
  (widget) => widget is VexButton && widget.label == label,
);

Finder input(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is VexInput && widget.label == label) ||
      (widget is CodeTextField && widget.label == label) ||
      (widget is SyntaxEditor && widget.label == label),
);

Future<void> enter(WidgetTester tester, String label, String text) async {
  final editor = find.descendant(
    of: input(label),
    matching: find.byType(EditableText),
  );
  await tester.tap(editor);
  await tester.enterText(editor, text);
  await tester.pumpAndSettle();
}

Future<void> typeCode(WidgetTester tester, String text) async {
  final state =
      tester.testTextInput.log
              .lastWhere((call) => call.method == 'TextInput.setEditingState')
              .arguments
          as Map;
  final offset = state['selectionBase'] as int;
  final end = offset + text.length;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.textInput.name,
    const JSONMethodCodec().encodeMethodCall(
      MethodCall('TextInputClient.updateEditingStateWithDeltas', [
        -1,
        {
          'deltas': [
            {
              'oldText': state['text'],
              'deltaText': text,
              'deltaStart': offset,
              'deltaEnd': state['selectionExtent'],
              'selectionBase': end,
              'selectionExtent': end,
              'selectionAffinity': 'TextAffinity.downstream',
              'selectionIsDirectional': false,
              'composingBase': -1,
              'composingExtent': -1,
            },
          ],
        },
      ]),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Windows HTML wheel and trackpad input are forwarded once', (
    tester,
  ) async {
    final received = <(Offset, Offset)>[];
    var nativeEvents = 0;
    var clicks = 0;
    await tester.pumpWidget(
      Center(
        child: SizedBox(
          width: 200,
          height: 100,
          child: WindowsWebViewScroll(
            onScroll: (position, delta) => received.add((position, delta)),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => clicks++,
              onPointerSignal: (_) => nativeEvents++,
              onPointerPanZoomUpdate: (_) => nativeEvents++,
            ),
          ),
        ),
      ),
    );
    final location =
        tester.getTopLeft(find.byType(WindowsWebViewScroll)) +
        const Offset(20, 25);
    for (final delta in const [Offset(8, -40), Offset(-8, 40)]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: location,
          scrollDelta: delta,
          viewId: tester.view.viewId,
        ),
      );
    }
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await gesture.panZoomStart(location);
    await gesture.panZoomUpdate(location, pan: const Offset(0, 10));
    await gesture.panZoomEnd();
    await tester.tapAt(location);
    expect(received, const [
      (Offset(20, 25), Offset(8, -40)),
      (Offset(20, 25), Offset(-8, 40)),
      (Offset(20, 25), Offset(0, -10)),
    ]);
    expect(nativeEvents, 0);
    expect(clicks, 1);
  });

  test('sends JSON, URL encoded and multipart request bodies', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      request.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'type': request.headers.contentType?.toString(),
            'body': body,
          }),
        );
      await request.response.close();
    });
    final transport = IoRequestTransport(
      createClient: () => _RealHttp().createHttpClient(null),
    );
    final url = 'http://127.0.0.1:${server.port}/body';
    final directory = await Directory.systemTemp.createTemp('req-vex-attach-');
    addTearDown(() => directory.delete(recursive: true));
    final attachment = await File(
      '${directory.path}/fixture.bin',
    ).writeAsString('attachment contents');
    final fields = [
      const RequestBodyField('tag', 'a + b'),
      const RequestBodyField('tag', 'Việt'),
      RequestBodyField(
        'upload',
        '',
        type: RequestBodyFieldType.file,
        filePath: attachment.path,
      ),
    ];

    Future<Map<String, dynamic>> send(
      RequestBodyMode mode, {
      String body = '',
    }) async {
      final request = CollectionRequestContext.resolve(
        RequestData(
          method: 'POST',
          url: url,
          bodyMode: mode,
          body: body,
          bodyFields: fields,
        ),
        const [],
      );
      final result = await transport.start(request).response;
      return jsonDecode(result.rawBody) as Map<String, dynamic>;
    }

    expect(await send(RequestBodyMode.json, body: '{"ok":true}'), {
      'type': 'application/json',
      'body': '{"ok":true}',
    });
    final commented = await send(
      RequestBodyMode.json,
      body:
          '{\n// {{ignored}}\n"url": "https://example.test/*keep*/" /* drop */\n}',
    );
    expect(commented['body'], isNot(contains('ignored')));
    expect(commented['body'], isNot(contains('drop')));
    expect(jsonDecode(commented['body'] as String), {
      'url': 'https://example.test/*keep*/',
    });
    await expectLater(
      send(RequestBodyMode.json, body: 'invalid'),
      throwsA(
        isA<RequestFailure>().having(
          (error) => error.kind,
          'kind',
          RequestFailureKind.invalid,
        ),
      ),
    );
    expect(await send(RequestBodyMode.urlEncoded), {
      'type': 'application/x-www-form-urlencoded',
      'body': 'tag=a+%2B+b&tag=Vi%E1%BB%87t',
    });
    final multipart = await send(RequestBodyMode.formData);
    final mediaType = ContentType.parse(multipart['type'] as String);
    final boundary = mediaType.parameters['boundary']!;
    final body = multipart['body'] as String;
    expect(mediaType.mimeType, 'multipart/form-data');
    expect(body, startsWith('--$boundary\r\n'));
    expect(body, endsWith('--$boundary--\r\n'));
    expect('name="tag"'.allMatches(body), hasLength(2));
    expect(body, contains('\r\n\r\na + b\r\n'));
    expect(body, contains('\r\n\r\nViệt\r\n'));
    expect(body, contains('name="upload"; filename="fixture.bin"'));
    expect(body, contains('\r\n\r\nattachment contents\r\n'));
    await attachment.delete();
    await expectLater(
      send(RequestBodyMode.formData),
      throwsA(
        isA<RequestFailure>().having(
          (error) => error.detail,
          'detail',
          contains('Choose it again'),
        ),
      ),
    );
  });

  testWidgets('renders distinct JavaScript and JSON token colors', (
    tester,
  ) async {
    await loadScreenshotFonts(tester);
    await setSizeAndPump(tester, const Size(960, 330));
    final script = TextEditingController(
      text:
          'const count = 42;\nconsole.log("ready", count);\n// A response is ready.\nconsole.log(variables.token, variables.shared);',
    );
    final json = TextEditingController(
      text:
          '{\n  "status": "ready",\n  "count": 42,\n  "active": true,\n  "token": "{{token}}",\n  "shared": "{{shared}}"\n}',
    );
    addTearDown(script.dispose);
    addTearDown(json.dispose);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: WidgetsApp(
          color: VexTheme.paper,
          debugShowCheckedModeBanner: false,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: ColoredBox(
            color: VexTheme.paper,
            child: Row(
              children: [
                Expanded(
                  child: SyntaxEditor(
                    controller: script,
                    language: CodeLanguage.javascript,
                    label: 'JavaScript request script',
                    environmentVariables: const {'token'},
                    lineNumbers: true,
                  ),
                ),
                const SizedBox(
                  width: 1,
                  child: ColoredBox(color: VexTheme.line),
                ),
                Expanded(
                  child: SyntaxEditor(
                    controller: json,
                    language: CodeLanguage.json,
                    label: 'JSON body',
                    lineNumbers: true,
                    variables: const {'token': 'demo', 'shared': 'common'},
                    environmentVariables: const {'token'},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    TextStyle? styleAt(CodeLanguage language, int line, int offset) {
      final gutter = tester.widget<DefaultCodeLineNumber>(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is SyntaxEditor && widget.language == language,
          ),
          matching: find.byType(DefaultCodeLineNumber),
        ),
      );
      final paragraph = gutter.notifier.value?.paragraphs.elementAtOrNull(line);
      final position = paragraph?.getOffset(TextPosition(offset: offset));
      return position == null
          ? null
          : paragraph!.getSpanForPosition(position)?.style;
    }

    Color? colorAt(CodeLanguage language, int line, int offset) =>
        styleAt(language, line, offset)?.color;

    await pumpUntil(
      tester,
      () =>
          colorAt(CodeLanguage.javascript, 1, 14) ==
              CodeEditorTheme.string.color &&
          colorAt(CodeLanguage.json, 1, 15) == CodeEditorTheme.string.color &&
          colorAt(CodeLanguage.javascript, 0, 8) ==
              CodeEditorTheme.variable.color,
    );
    expect(
      colorAt(CodeLanguage.javascript, 0, 2),
      CodeEditorTheme.keyword.color,
    );
    expect(
      colorAt(CodeLanguage.javascript, 1, 2),
      CodeEditorTheme.builtIn.color,
    );
    expect(
      colorAt(CodeLanguage.javascript, 1, 9),
      CodeEditorTheme.function.color,
    );
    expect(
      colorAt(CodeLanguage.javascript, 2, 5),
      CodeEditorTheme.comment.color,
    );
    expect(colorAt(CodeLanguage.json, 1, 5), CodeEditorTheme.key.color);
    expect(colorAt(CodeLanguage.json, 2, 12), CodeEditorTheme.number.color);
    expect(colorAt(CodeLanguage.json, 3, 13), CodeEditorTheme.literal.color);
    expect(
      colorAt(CodeLanguage.javascript, 1, 23),
      CodeEditorTheme.variable.color,
    );
    expect(
      colorAt(CodeLanguage.json, 4, 16),
      CodeEditorTheme.placeholder.color,
    );
    expect(styleAt(CodeLanguage.javascript, 0, 8)?.fontStyle, isNull);
    expect(
      styleAt(CodeLanguage.javascript, 3, 23)?.fontStyle,
      FontStyle.italic,
    );
    expect(styleAt(CodeLanguage.javascript, 3, 40)?.fontStyle, isNull);
    expect(styleAt(CodeLanguage.json, 4, 16)?.fontStyle, FontStyle.italic);
    expect(styleAt(CodeLanguage.json, 5, 18)?.fontStyle, isNull);
    await capture(tester, boundary, 'code-editor-theme');
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('edits scripts and formats JSON with variable suggestions', (
    tester,
  ) async {
    final tab = RequestTab(const RequestData(bodyMode: RequestBodyMode.json))
      ..requestSection = 3;
    addTearDown(tab.dispose);
    var edits = 0;
    await tester.pumpWidget(
      WidgetsApp(
        color: VexTheme.paper,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: StatefulBuilder(
          builder: (context, setState) => RequestPanel(
            tab: tab,
            variables: const {'item.id': '42'},
            environmentVariables: const {'item.id'},
            onSelect: (index) => setState(() => tab.requestSection = index),
            onEdited: () => edits++,
            onRemoveField: (_, _) {},
          ),
        ),
      ),
    );

    expect(find.text('Write a JavaScript request script'), findsOneWidget);
    final editor = find.byType(CodeEditor);
    expect(tester.widget<CodeEditor>(editor).style!.codeTheme!.languages.keys, [
      'javascript',
    ]);
    expect(find.byType(DefaultCodeLineNumber), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(editor) + const Offset(72, 18));
    await tester.pumpAndSettle();
    await typeCode(tester, "const message = 'hello';\n// draft");
    expect(tab.data.script, "const message = 'hello';\n// draft");
    expect(edits, 1);

    final scriptController = tester.widget<CodeEditor>(editor).controller!;
    scriptController.selectAll();
    await tester.pump();
    await typeCode(tester, 'console.l("")');
    scriptController.selection = const CodeLineSelection.collapsed(
      index: 0,
      offset: 9,
    );
    await tester.pump();
    await typeCode(tester, 'o');
    expect(button('log'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tab.data.script, 'console.log("")');

    scriptController.selectAll();
    await tester.pump();
    await typeCode(tester, 'request.setH');
    expect(button('setHeader'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tab.data.script, 'request.setHeader');

    tab.script.text = '// draft\nconst total =';
    await tester.pump(const Duration(milliseconds: 300));
    final scriptDiagnostic = find.textContaining('JavaScript syntax');
    await pumpUntil(tester, () => scriptDiagnostic.evaluate().isNotEmpty);
    expect(find.textContaining('Line 2, column 14'), findsOneWidget);
    tab.script.text = 'const total = 42;';
    await tester.pump();
    expect(scriptDiagnostic, findsNothing);

    await tester.tap(button('Body'));
    await tester.pumpAndSettle();
    expect(tester.widget<CodeEditor>(editor).style!.codeTheme!.languages.keys, [
      'json',
    ]);
    await tester.tapAt(tester.getTopLeft(editor) + const Offset(72, 18));
    await tester.pumpAndSettle();
    await typeCode(tester, '{"id":{{it');
    expect(button('item.id, 42'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tab.data.body, '{"id":{{item.id}}');
    await typeCode(tester, '}');
    await tester.tap(button('Format JSON'));
    await tester.pumpAndSettle();
    expect(tab.data.body, '{\n  "id": {{item.id}}\n}');
    expect(tester.widget<CodeEditor>(editor).controller!.text, tab.data.body);

    final gutter = tester.widget<DefaultCodeLineNumber>(
      find.byType(DefaultCodeLineNumber),
    );
    final line = gutter.notifier.value!.paragraphs.singleWhere(
      (paragraph) => paragraph.index == 1,
    );
    final variableOffset = line.getOffset(const TextPosition(offset: 12))!;
    final span = line.getSpanForPosition(variableOffset) as TextSpan;
    expect(span.text, '{{item.id}}');
    expect(span.style?.color, CodeEditorTheme.placeholder.color);
    expect(span.style?.fontStyle, FontStyle.italic);
    expect(
      span.style?.backgroundColor,
      CodeEditorTheme.placeholder.backgroundColor,
    );

    await tester.tapAt(tester.getTopLeft(editor) + const Offset(72, 18));
    await tester.pumpAndSettle();
    final controller = tester.widget<CodeEditor>(editor).controller!;
    controller.selectAll();
    await tester.pumpAndSettle();
    await typeCode(tester, '{"ok":true}');
    expect(tab.data.body, '{\n  "ok": true\n}');
    expect(controller.text, tab.data.body);
    tab.body.text = '{\n  "id": {{item.id}},\n  "active": }\n}';
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Line 3, column 13'), findsOneWidget);
    tab.body.text = '{\n  "id": {{item.id}},\n  "active": true\n}';
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Line 3, column 13'), findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('folds and comments JavaScript and JSON drafts', (tester) async {
    const script = 'if (true) {\n  // A comment with }\n  run();\n}';
    const json = '{\n  "id": 42,\n  "active": true\n}';
    final tab = RequestTab(
      const RequestData(
        script: script,
        body: json,
        bodyMode: RequestBodyMode.json,
      ),
    )..requestSection = 3;
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: VexTheme.paper,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: StatefulBuilder(
          builder: (_, setState) => RequestPanel(
            tab: tab,
            variables: const {},
            onSelect: (index) => setState(() => tab.requestSection = index),
            onEdited: () {},
            onRemoveField: (_, _) {},
          ),
        ),
      ),
    );
    final editor = find.byType(CodeEditor);
    final gutter = find.byType(DefaultCodeChunkIndicator);
    Future<void> toggleFold() async {
      final bounds = tester.getRect(gutter);
      await tester.tapAt(Offset(bounds.center.dx, bounds.top + 6));
      await tester.pumpAndSettle();
    }

    Future<void> toggleComment({bool block = false}) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      if (block) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash);
      if (block) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
    }

    Future<void> checkFold(TextEditingController draft, String source) async {
      final code = tester.widget<CodeEditor>(editor).controller!;
      final chunks = tester
          .widget<DefaultCodeChunkIndicator>(gutter)
          .controller;
      await pumpUntil(tester, () => chunks.canCollapse(0));
      await toggleFold();
      expect(code.codeLines.length, 2);
      expect(draft.text, source);
      code.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
      await tester.pumpAndSettle();
      expect(draft.selection.baseOffset, source.lastIndexOf('}'));
      await toggleFold();
      expect(code.codeLines.length, 4);
      expect(draft.text, source);
    }

    Future<void> checkComment(
      TextEditingController draft,
      String source,
      int line,
    ) async {
      await tester.tapAt(tester.getTopRight(gutter) + const Offset(14, 7));
      await tester.pumpAndSettle();
      final code = tester.widget<CodeEditor>(editor).controller!;
      code.selection = CodeLineSelection.collapsed(index: line, offset: 2);
      await tester.pumpAndSettle();
      await toggleComment();
      expect(draft.text.split('\n')[line], startsWith('  // '));
      await toggleComment();
      expect(draft.text, source);
    }

    await checkFold(tab.script, script);
    await checkComment(tab.script, script, 2);
    final scriptController = tester.widget<CodeEditor>(editor).controller!;
    scriptController.selection = const CodeLineSelection(
      baseIndex: 2,
      baseOffset: 2,
      extentIndex: 2,
      extentOffset: 8,
    );
    await tester.pump();
    await toggleComment(block: true);
    expect(tab.script.text, contains('/* run(); */'));
    await toggleComment(block: true);
    expect(tab.script.text, script);
    await tester.tap(button('Body'));
    await tester.pumpAndSettle();
    await checkFold(tab.body, json);
    await checkComment(tab.body, json, 1);
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('request body numbers follow source lines across soft wraps', (
    tester,
  ) async {
    final tab = RequestTab(const RequestData(bodyMode: RequestBodyMode.json))
      ..requestSection = 2;
    addTearDown(tab.dispose);
    await setSizeAndPump(tester, const Size(320, 420));
    await tester.pumpWidget(
      WidgetsApp(
        color: VexTheme.paper,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: RequestPanel(
          tab: tab,
          variables: const {},
          onSelect: (_) {},
          onEdited: () {},
          onRemoveField: (_, _) {},
        ),
      ),
    );
    tab.body.text = '"${'x' * 70}"\n{}\n';
    await tester.pumpAndSettle();
    final gutter = find.descendant(
      of: input('JSON request body'),
      matching: find.byType(DefaultCodeLineNumber),
    );
    final canvas = TestRecordingCanvas();
    tester
        .renderObject<RenderBox>(gutter)
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    final positions = [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawParagraph)
          (call.invocation.positionalArguments[1] as Offset).dy,
    ];
    expect(positions, hasLength(3));
    expect(
      positions[1] - positions[0],
      greaterThan(positions[2] - positions[1]),
    );
  });

  testWidgets('selects and replaces a multipart file with the file picker', (
    tester,
  ) async {
    final path = Directory.systemTemp.uri.resolve('fixture.txt').toFilePath();
    final replacement = Directory.systemTemp.uri
        .resolve('replacement.txt')
        .toFilePath();
    final picks = [XFile(path), XFile(replacement)].iterator;
    final tab = RequestTab(
      const RequestData(
        bodyMode: RequestBodyMode.formData,
        bodyFields: [RequestBodyField('upload', 'text draft')],
      ),
    )..requestSection = 2;
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: VexTheme.paper,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: StatefulBuilder(
          builder: (_, setState) => RequestPanel(
            tab: tab,
            variables: const {},
            onSelect: (_) {},
            onEdited: () => setState(() {}),
            onRemoveField: (_, _) {},
            pickBodyFile: () async => picks.moveNext() ? picks.current : null,
          ),
        ),
      ),
    );
    expect(find.text('Type'), findsOneWidget);
    await tester.tap(button('Body field 1 type, Text'));
    await tester.pumpAndSettle();
    await tester.tap(button('File'));
    await tester.pumpAndSettle();
    await tester.tap(button('Choose file for body field 1'));
    await tester.pumpAndSettle();
    expect(find.text('fixture.txt'), findsOneWidget);
    final field = tab.data.bodyFields.single;
    expect(field.type, RequestBodyFieldType.file);
    expect(field.filePath, path);
    await tester.tap(button('Choose file for body field 1, fixture.txt'));
    await tester.pumpAndSettle();
    expect(find.text('replacement.txt'), findsOneWidget);
    expect(tab.data.bodyFields.single.filePath, replacement);
    await tester.tap(button('Body field 1 type, File'));
    await tester.pumpAndSettle();
    await tester.tap(button('Text'));
    await tester.pumpAndSettle();
    expect(find.text('text draft'), findsOneWidget);
  });

  test('combines repeated parameters without losing existing query values', () {
    const data = RequestData(
      url: 'https://example.test/items?tag=one&tag=two',
      params: [Field('tag', 'three & four'), Field('', 'ignored')],
    );
    expect(data.uri.queryParametersAll['tag'], ['one', 'two', 'three & four']);
    expect(
      () => const RequestData(url: 'file:///test').uri,
      throwsFormatException,
    );
  });

  test(
    'sends a real HTTP request and keeps a 422 response inspectable',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final requestSeen = server.first.then((request) async {
        final body = await utf8.decoder.bind(request).join();
        request.response
          ..statusCode = 422
          ..headers.contentType = ContentType.json
          ..headers.set('x-request-id', 'fixture-1')
          ..write('{"error":"Invalid item"}');
        await request.response.close();
        return (
          request.method,
          request.uri.queryParametersAll,
          request.headers.value('x-fixture'),
          body,
        );
      });

      final transport = IoRequestTransport(
        createClient: () => _RealHttp().createHttpClient(null),
      );
      final operation = transport.start(
        RequestData(
          method: 'POST',
          url: 'http://127.0.0.1:${server.port}/items?tag=one',
          params: const [Field('tag', 'two')],
          headers: const [Field('x-fixture', 'yes')],
          body: '{"name":""}',
        ),
      );
      addTearDown(operation.cancel);
      final response = await operation.response;
      final (method, params, header, body) = await requestSeen;
      expect(method, 'POST');
      expect(params['tag'], ['one', 'two']);
      expect(header, 'yes');
      expect(body, '{"name":""}');
      expect(response.status, 422);
      expect(response.isJson, isTrue);
      expect(response.body, contains('"error": "Invalid item"'));
      expect(response.rawBody, contains('"error":"Invalid item"'));
      expect(response.sourceUri?.path, '/items');
      expect(response.sourceUri?.queryParametersAll['tag'], ['one', 'two']);
      expect(
        response.headers.any(
          (entry) => entry.name == 'x-request-id' && entry.value == 'fixture-1',
        ),
        isTrue,
      );
    },
  );

  test(
    'loads the existing workspace file format and preserves its data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'req-vex-format-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/workspace.json');
      const request = {
        'method': 'POST',
        'url': 'https://example.test/items',
        'params': [
          ['tag', 'one'],
          ['tag', 'two'],
        ],
        'headers': [
          ['x-fixture', 'yes'],
        ],
        'body': '{"name":"Example"}',
      };
      final existing = {
        'collections': [
          {
            'id': 'collection-id',
            'name': 'Catalog',
            'requests': [
              {'id': 'request-id', 'name': 'Create item', 'request': request},
            ],
          },
        ],
        'history': [
          {'request': request, 'at': '2026-12-01T00:00:00.000Z', 'status': 422},
          {
            'request': request,
            'at': '2026-11-30T00:00:00.000Z',
            'status': null,
          },
        ],
      };
      await file.writeAsString(jsonEncode(existing));
      final repository = JsonWorkspaceRepository(() async => file);
      final loaded = await repository.load();
      expect(
        loaded.collections.single.requests.single.request.params.last.value,
        'two',
      );
      expect(loaded.history.first.status, 422);
      expect(loaded.history.last.status, isNull);
      await repository.save(loaded);
      expect(jsonDecode(await file.readAsString()), existing);
    },
  );

  testWidgets('edits, saves and reopens a request across workspace layouts', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('req-vex-test-');
    addTearDown(() => directory.deleteSync(recursive: true));
    const storage = MethodChannel('req_vex/storage');
    if (Platform.isMacOS) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        storage,
        (_) async => directory.path,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          storage,
          null,
        ),
      );
    }

    await loadScreenshotFonts(tester);
    final boundary = GlobalKey();
    await setSizeAndPump(tester, const Size(1270, 760));
    await tester.pumpWidget(RepaintBoundary(key: boundary, child: createApp()));
    await pumpUntil(
      tester,
      () => tester.widget<VexButton>(button('New collection')).onPress != null,
    );
    expect(
      tester.getTopLeft(button('Params')).dy,
      tester.getTopLeft(button('Body').first).dy,
    );
    expect(find.text('No response yet'), findsOneWidget);
    final footer = find.byType(WorkspaceFooter);
    expect(find.text('Local workspace'), findsOneWidget);
    expect(tester.getBottomLeft(footer).dy, 760);
    expect(button('Hide sidebar'), findsOneWidget);
    expect(button('Hide Response pane'), findsOneWidget);
    expect(tester.getSize(button('Hide sidebar')), const Size(24, 24));
    expect(tester.getSize(button('Hide Response pane')), const Size(24, 24));
    expect(find.text('⌘+Enter'), findsNothing);

    await tester.tap(button('HTTP method, GET'));
    await tester.pumpAndSettle();
    await tester.tap(button('POST'));
    await tester.pumpAndSettle();
    await enter(tester, 'Request URL', 'https://example.test/items?tag=one');

    expect(input('parameter 1 key'), findsOneWidget);
    await tester.pumpAndSettle();
    await enter(tester, 'parameter 1 key', 'tag');
    await enter(tester, 'parameter 1 value', 'two');
    expect(input('parameter 2 key'), findsOneWidget);
    await enter(tester, 'parameter 2 key', 'tag');
    await enter(tester, 'parameter 2 value', '{{unused}}');
    await tester.tap(button('Enable parameter 2'));
    await tester.pumpAndSettle();
    expect(input('parameter 3 key'), findsOneWidget);

    await tester.tap(button('Body').first);
    await tester.pumpAndSettle();
    await enter(tester, 'Raw request body', '{"name":"Example"}');
    await tester.tap(button('Save request'));
    await tester.pumpAndSettle();
    await enter(tester, 'Request name', 'Create item');
    await enter(tester, 'New collection name', 'Catalog');
    await tester.tap(button('Save'));
    await tester.pumpAndSettle();
    final localFile = File('${directory.path}/Req Vex/workspace.json');
    await pumpUntil(tester, localFile.existsSync);
    final saved =
        jsonDecode(localFile.readAsStringSync()) as Map<String, Object?>;
    final collection =
        (saved['collections']! as List<Object?>).first! as Map<String, Object?>;
    final request =
        (collection['requests']! as List<Object?>).first!
            as Map<String, Object?>;
    expect(
      (request['request']! as Map<String, Object?>)['body'],
      '{"name":"Example"}',
    );

    expect(button('Open Create item'), findsOneWidget);
    await tester.tap(button('Close Create item'));
    await tester.pumpAndSettle();
    await tester.tap(button('Open Create item'));
    await tester.pumpAndSettle();
    final url = tester.widget<VexInput>(input('Request URL'));
    expect(url.controller.text, 'https://example.test/items?tag=one');
    expect(
      tester.widget<VexInput>(input('parameter 1 value')).controller.text,
      'two',
    );
    expect(
      tester.widget<VexInput>(input('parameter 2 value')).controller.text,
      '{{unused}}',
    );
    expect(button('HTTP method, POST'), findsOneWidget);
    final requestHeading = find.byType(Table).first;
    final requestPane = find.byType(RequestPanel);
    expect(
      tester.getTopLeft(requestHeading).dx,
      tester.getTopLeft(requestPane).dx,
    );
    expect(
      tester.getSize(requestHeading).width,
      tester.getSize(requestPane).width,
    );

    expect(tester.widget<VexButton>(button('Workspace')).selected, isTrue);
    await tester.tap(button('History'));
    await tester.pumpAndSettle();
    expect(tester.widget<VexButton>(button('History')).selected, isTrue);
    expect(input('Filter history'), findsOneWidget);
    expect(button('Open Create item'), findsNothing);
    await tester.tap(button('Workspace'));
    await tester.pumpAndSettle();
    expect(button('Open Create item'), findsOneWidget);
    await capture(tester, boundary, 'workspace-wide');

    final sidebar = find.byType(WorkspaceSidebar);
    final sidebarDivider = find.byWidgetPredicate(
      (widget) => widget is Splitter && widget.label == 'Resize sidebar',
    );
    final originalSidebarWidth = tester.getSize(sidebar).width;
    await tester.drag(sidebarDivider, const Offset(80, 0));
    await tester.pumpAndSettle();
    final resizedSidebarWidth = tester.getSize(sidebar).width;
    expect(resizedSidebarWidth, greaterThan(originalSidebarWidth));
    await capture(tester, boundary, 'workspace-wide-resized');

    final responsePane = find.byType(ResponsePanel);
    final splitWidth = tester.getSize(responsePane).width;
    for (final label in ['Hide sidebar', 'Hide Response pane']) {
      expect(tester.widget<VexButton>(button(label)).selected, isFalse);
    }
    await tester.tap(button('Hide sidebar'));
    await tester.pumpAndSettle();
    expect(sidebar, findsNothing);
    expect(requestPane, findsOneWidget);
    expect(tester.getSize(responsePane).width, greaterThan(splitWidth));
    await tester.tap(button('Hide Response pane'));
    await tester.pumpAndSettle();
    expect(responsePane, findsNothing);
    expect(requestPane, findsOneWidget);
    expect(
      tester.widget<VexInput>(input('parameter 1 value')).controller.text,
      'two',
    );
    await tester.tap(button('Show sidebar'));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, resizedSidebarWidth);
    await tester.tap(button('Show Response pane'));
    await tester.pumpAndSettle();
    expect(tester.getSize(responsePane).width, splitWidth);

    await setSizeAndPump(tester, const Size(760, 520));
    await tester.drag(sidebarDivider, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, lessThanOrEqualTo(340));
    expect(tester.getSize(input('Request URL')).width, greaterThan(60));
    expect(tester.takeException(), isNull);
    await setSizeAndPump(tester, const Size(600, 520));
    expect(input('Filter collections'), findsNothing);
    await tester.tap(button('History'));
    await tester.pumpAndSettle();
    expect(input('Filter history'), findsOneWidget);
    await tester.tap(button('Workspace'));
    await tester.pumpAndSettle();
    expect(input('Filter collections'), findsOneWidget);
    await capture(tester, boundary, 'workspace-narrow-sidebar');
    await tester.tap(button('Open Create item'));
    await tester.pumpAndSettle();
    expect(input('Filter collections'), findsNothing);

    expect(button('Response'), findsOneWidget);
    await tester.tap(button('Response'));
    await tester.pumpAndSettle();
    expect(find.text('No response yet'), findsOneWidget);
    expect(tester.getBottomLeft(footer).dy, 520);
    await tester.tap(button('Show sidebar'));
    await tester.pumpAndSettle();
    final compactSidebarWidth = tester.getSize(sidebar).width;
    await tester.drag(sidebarDivider, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, lessThan(compactSidebarWidth));
    await tester.tap(button('Hide sidebar'));
    await tester.pumpAndSettle();
    expect(sidebar, findsNothing);
    expect(responsePane, findsOneWidget);

    await tester.tap(button('Request'));
    await tester.pumpAndSettle();
    await tester.tap(button('Hide Response pane'));
    await tester.pumpAndSettle();
    expect(button('Response'), findsNothing);
    expect(requestPane, findsOneWidget);
    await tester.tap(button('Show Response pane'));
    await tester.pumpAndSettle();
    expect(button('Response'), findsOneWidget);
    expect(requestPane, findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, boundary, 'workspace-narrow');

    await tester.tap(button('Close Create item'));
    await tester.pumpAndSettle();
    expect(find.text('Local workspace'), findsOneWidget);
    expect(tester.widget<VexButton>(button('Show sidebar')).onPress, isNotNull);
    expect(
      tester.widget<VexButton>(button('Hide Response pane')).onPress,
      isNull,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !Platform.isMacOS);

  testWidgets('shows response status and measurements in a narrow pane', (
    tester,
  ) async {
    await loadScreenshotFonts(tester);
    await setSizeAndPump(tester, const Size(320, 420));
    final boundary = GlobalKey();
    final tab = RequestTab(const RequestData())
      ..response = const ResponseData(
        status: 200,
        reason: 'OK',
        elapsed: Duration(milliseconds: 148),
        bytes: 72,
        body:
            '{\n  "id": "item_42",\n  "name": "Field notebook with a deliberately long description",\n  "in_stock": true\n}',
        rawBody: '{"id":"item_42","name":"Field notebook","in_stock":true}',
        headers: [Field('Content-Type', 'application/json')],
        truncated: false,
        isJson: true,
      );
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: WidgetsApp(
          color: const Color(0xFFFFFFFF),
          debugShowCheckedModeBanner: false,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: StatefulBuilder(
            builder: (context, setState) => ResponsePanel(
              tab: tab,
              onSelect: (index) => setState(() => tab.responseSection = index),
              onFormatSelected: (format) =>
                  setState(() => tab.responseBodyFormat = format),
            ),
          ),
        ),
      ),
    );
    expect(find.text('200 OK'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('200 OK')).style?.color,
      VexTheme.success,
    );
    expect(find.text('148 ms'), findsOneWidget);
    expect(find.text('72 B'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, boundary, 'response-narrow');

    final source = find.byType(CodeEditor);
    final field = tester.widget<CodeEditor>(source);
    expect(field.readOnly, isTrue);
    expect(button('Copy response'), findsNothing);
    expect(field.wordWrap, isFalse);
    final horizontal = find.descendant(
      of: source,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    expect(
      tester.state<ScrollableState>(horizontal).position.maxScrollExtent,
      greaterThan(0),
    );
    final gutter = find.byType(DefaultCodeLineNumber);
    final origin = tester.getTopRight(gutter) + const Offset(26, 6);
    final mouse = await tester.startGesture(
      origin,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(25, 20));
    await mouse.moveBy(const Offset(45, 25));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(field.controller!.selectedText, contains('\n'));
    final folds = find.byType(DefaultCodeChunkIndicator);
    final chunks = tester.widget<DefaultCodeChunkIndicator>(folds).controller;
    await pumpUntil(tester, () => chunks.canCollapse(0));
    final foldBounds = tester.getRect(folds);
    await tester.tapAt(Offset(foldBounds.center.dx, foldBounds.top + 6));
    await tester.pumpAndSettle();
    expect(field.controller!.codeLines.length, 2);
    expect(field.controller!.text, tab.response!.body);

    Future<void> chooseFormat(String current, String next) async {
      await tester.tap(button('Response body format, $current'));
      await tester.pumpAndSettle();
      await tester.tap(button(next));
      await tester.pumpAndSettle();
      expect(button('Response body format, $next'), findsOneWidget);
    }

    await chooseFormat('JSON', 'Raw');
    expect(find.text(tab.response!.rawBody), findsOneWidget);
    await chooseFormat('Raw', 'JSON');
    expect(
      tester.widget<CodeEditor>(source).controller!.text,
      tab.response!.body,
    );

    if (Platform.isWindows) {
      await chooseFormat('JSON', 'HTML');
      expect(
        tester
            .widget<ResponseHtmlPreview>(find.byType(ResponseHtmlPreview))
            .html,
        tab.response!.rawBody,
      );
    }

    await tester.tap(button('Headers'));
    await tester.pumpAndSettle();
    expect(find.byType(FieldTable), findsOneWidget);
    expect(tester.getTopLeft(find.byType(Table).first).dx, 0);
    expect(tester.getSize(find.byType(Table).first).width, 320);
    expect(find.text('Content-Type'), findsOneWidget);
    expect(find.text('application/json'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Value')).dx,
      tester.getTopLeft(find.text('application/json')).dx,
    );
    expect(tester.takeException(), isNull);
    await capture(tester, boundary, 'response-headers');
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
}

Future<void> loadScreenshotFonts(WidgetTester tester) async {
  if (!Platform.environment.containsKey('REQ_VEX_SCREENSHOTS')) return;
  await tester.runAsync(() async {
    if (Platform.isMacOS) {
      for (final (file, family) in [
        ('HelveticaNeue.ttc', 'Helvetica Neue'),
        ('Menlo.ttc', 'Menlo'),
      ]) {
        await ui.loadFontFromList(
          await File('/System/Library/Fonts/$file').readAsBytes(),
          fontFamily: family,
        );
      }
    }
    final icons = FontLoader('packages/lucide_icons_flutter/Lucide300')
      ..addFont(
        rootBundle.load(
          'packages/lucide_icons_flutter/assets/build_font/LucideVariable-w300.ttf',
        ),
      );
    await icons.load();
  });
}

Future<void> pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 50 && !ready(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();
  }
  expect(ready(), isTrue);
}

Future<void> setSizeAndPump(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  final destination = Platform.environment['REQ_VEX_SCREENSHOTS'];
  if (destination == null) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '$destination/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

class _RealHttp extends HttpOverrides {}
