import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/application/request_failure.dart';
import 'package:req_vex/application/request_failure_kind.dart';
import 'package:req_vex/main.dart';
import 'package:req_vex/data/io_request_transport.dart';
import 'package:req_vex/data/json_workspace_repository.dart';
import 'package:req_vex/domain/field.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/domain/response_data.dart';
import 'package:req_vex/presentation/controls/vex_button.dart';
import 'package:req_vex/presentation/controls/vex_input.dart';
import 'package:req_vex/presentation/controls/code_text_field.dart';
import 'package:req_vex/presentation/theme/vex_theme.dart';
import 'package:req_vex/presentation/workspace/field_table.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';
import 'package:req_vex/presentation/workspace/request_tab.dart';
import 'package:req_vex/presentation/workspace/response_html_preview.dart';
import 'package:req_vex/presentation/workspace/response_panel.dart';
import 'package:req_vex/presentation/workspace/windows_webview_scroll.dart';
import 'package:req_vex/presentation/workspace/workspace_footer.dart';

Finder button(String label) => find.byWidgetPredicate(
  (widget) => widget is VexButton && widget.label == label,
);

Finder input(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is VexInput && widget.label == label) ||
      (widget is CodeTextField && widget.label == label),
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
          kind: PointerDeviceKind.mouse,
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
      final result = await transport
          .start(
            RequestData(
              method: 'POST',
              url: url,
              bodyMode: mode,
              body: body,
              bodyFields: fields,
            ),
          )
          .response;
      return jsonDecode(result.rawBody) as Map<String, dynamic>;
    }

    expect(await send(RequestBodyMode.json, body: '{"ok":true}'), {
      'type': 'application/json',
      'body': '{"ok":true}',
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
          onAddField: (_) {},
          onRemoveField: (_, _) {},
        ),
      ),
    );
    await enter(tester, 'JSON request body', '"${'x' * 70}"\n{}\n');
    final gutter = find.descendant(
      of: input('JSON request body'),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null,
      ),
    );
    final canvas = TestRecordingCanvas();
    tester
        .widget<CustomPaint>(gutter)
        .painter!
        .paint(canvas, tester.getSize(gutter));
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
            onAddField: (_) {},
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
    expect(button('Hide Request pane'), findsOneWidget);
    expect(button('Hide Response pane'), findsOneWidget);
    expect(tester.getSize(button('Hide Request pane')), const Size(24, 24));
    expect(tester.getSize(button('Hide Response pane')), const Size(24, 24));
    expect(find.text('⌘+Enter'), findsNothing);

    await tester.tap(button('HTTP method, GET'));
    await tester.pumpAndSettle();
    await tester.tap(button('POST'));
    await tester.pumpAndSettle();
    await enter(tester, 'Request URL', 'https://example.test/items?tag=one');

    await tester.tap(button('Add parameter'));
    await tester.pumpAndSettle();
    await enter(tester, 'parameter 1 key', 'tag');
    await enter(tester, 'parameter 1 value', 'two');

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
        jsonDecode(localFile.readAsStringSync()) as Map<String, dynamic>;
    expect(
      saved['collections'][0]['requests'][0]['request']['body'],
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

    final responsePane = find.byType(ResponsePanel);
    final splitWidth = tester.getSize(responsePane).width;
    await tester.tap(button('Hide Request pane'));
    await tester.pumpAndSettle();
    expect(requestPane, findsNothing);
    expect(tester.getSize(responsePane).width, greaterThan(splitWidth));
    await tester.tap(button('Hide Response pane'));
    await tester.pumpAndSettle();
    expect(responsePane, findsNothing);
    expect(find.text('Both panes are hidden'), findsOneWidget);
    await tester.tap(button('Show Request pane'));
    await tester.pumpAndSettle();
    expect(requestPane, findsOneWidget);
    expect(
      tester.widget<VexInput>(input('parameter 1 value')).controller.text,
      'two',
    );
    await tester.tap(button('Show Response pane'));
    await tester.pumpAndSettle();
    expect(tester.getSize(responsePane).width, splitWidth);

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
    await tester.tap(button('Hide Request pane'));
    await tester.pumpAndSettle();
    expect(button('Response'), findsNothing);
    expect(responsePane, findsOneWidget);
    await tester.tap(button('Show Request pane'));
    await tester.pumpAndSettle();
    expect(button('Response'), findsOneWidget);
    expect(requestPane, findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, boundary, 'workspace-narrow');

    await tester.tap(button('Close Create item'));
    await tester.pumpAndSettle();
    expect(find.text('Local workspace'), findsOneWidget);
    expect(
      tester.widget<VexButton>(button('Hide Request pane')).onPress,
      isNull,
    );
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

    final source = find.byType(EditableText);
    final field = tester.widget<EditableText>(source);
    expect(field.readOnly, isTrue);
    expect(button('Copy response'), findsNothing);
    final horizontal = find.descendant(
      of: find.byType(CodeTextField),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    expect(
      tester.state<ScrollableState>(horizontal).position.maxScrollExtent,
      greaterThan(0),
    );
    final origin = tester.getTopLeft(source) + const Offset(5, 8);
    final mouse = await tester.startGesture(
      origin,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(70, 18));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(
      field.controller.selection.textInside(field.controller.text),
      contains('\n'),
    );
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
      tester.widget<EditableText>(source).controller.text,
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
  });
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
