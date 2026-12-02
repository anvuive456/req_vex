import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/application/curl_request.dart';
import 'package:req_vex/application/request_transport.dart';
import 'package:req_vex/application/workspace_repository.dart';
import 'package:req_vex/application/workspace_snapshot.dart';
import 'package:req_vex/domain/field.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/presentation/req_vex_app.dart';

import 'workspace_test.dart'
    show button, capture, enter, input, loadScreenshotFonts, setSizeAndPump;

void main() {
  test(
    'imports a multiline browser cURL command with JSON and repeated params',
    () {
      final data = CurlRequest.parse(r"""
curl 'https://example.test/items?id=1&id=2' \
  -XPOST -H 'Content-Type: application/json' \
  -H 'X-Trace: first' -H "X-Trace: second" \
  --data-raw '{"name":"O'\''Brien"}' --compressed
""");
      expect(data.method, 'POST');
      expect(data.url, 'https://example.test/items');
      expect(data.params.map((field) => (field.name, field.value)), [
        ('id', '1'),
        ('id', '2'),
      ]);
      expect(data.headers.where((field) => field.name == 'X-Trace').length, 2);
      expect(data.bodyMode, RequestBodyMode.json);
      expect(jsonDecode(data.body), {'name': "O'Brien"});
    },
  );

  test('imports HEAD, URL-encoded data, cookies, and Basic auth', () {
    expect(CurlRequest.parse('curl -sSI https://example.test').method, 'HEAD');
    final query = CurlRequest.parse(
      "curl -G --data-urlencode 'q=a b' -u 'user:pass' -b 'a=1' https://example.test/?page=2",
    );
    expect(query.method, 'GET');
    expect(query.uri.query, 'page=2&q=a%20b');
    expect(query.body, isEmpty);
    expect(query.headers.map((field) => (field.name, field.value)), [
      ('Authorization', 'Basic dXNlcjpwYXNz'),
      ('Cookie', 'a=1'),
    ]);

    final form = CurlRequest.parse(
      "curl -d 'name=a+b' -d 'tag=x' https://example.test/",
    );
    expect(form.bodyMode, RequestBodyMode.urlEncoded);
    expect(form.bodyFields.map((field) => field.value), ['a b', 'x']);
  });

  test('decodes Bash ANSI-C escapes commonly used in browser commands', () {
    final data = CurlRequest.parse(r"""
curl https://example.test --data-raw $'Caf\xc3\xa9\nVi\u1ec7t'
""");
    expect(data.body, 'Café\nViệt');
  });

  test(
    'copies literal arguments without shell expansion or data file syntax',
    () {
      const request = RequestData(
        method: 'PATCH',
        url: 'https://example.test/items',
        params: [Field('id', 'one'), Field('id', 'two')],
        headers: [Field('X-Note', r"Price is $5; it's literal")],
        body: r"@'$(untouched)'",
      );
      final command = CurlRequest.format(request);
      final roundTrip = CurlRequest.parse(command);
      expect(command, contains(r'\'));
      expect(roundTrip.uri, request.uri);
      expect(roundTrip.method, request.method);
      expect(roundTrip.body, request.body);
      expect(roundTrip.headers.single.value, request.headers.single.value);
    },
  );

  test(
    'round-trips multipart literals and file paths without opening files',
    () {
      const request = RequestData(
        url: 'https://example.test/upload',
        method: 'POST',
        bodyMode: RequestBodyMode.formData,
        bodyFields: [
          RequestBodyField('note', '@literal;type=text/html'),
          RequestBodyField(
            'file',
            '',
            type: RequestBodyFieldType.file,
            filePath: '/path with space/report, final.txt',
          ),
        ],
      );
      final data = CurlRequest.parse(CurlRequest.format(request));
      expect(data.bodyMode, RequestBodyMode.formData);
      expect(data.bodyFields.first.value, '@literal;type=text/html');
      expect(data.bodyFields.last.type, RequestBodyFieldType.file);
      expect(data.bodyFields.last.filePath, request.bodyFields.last.filePath);
    },
  );

  test(
    'rejects shell expansions, file-backed data, and unrepresentable options',
    () {
      for (final input in [
        'curl https://example.test && curl https://other.test',
        r'curl "$(echo https://example.test)"',
        'curl -d @local.txt https://example.test',
        'curl --config settings.cfg https://example.test',
        'curl -k https://example.test',
      ]) {
        expect(
          () => CurlRequest.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
    },
  );

  testWidgets('imports cURL into a draft tab and copies the edited request', (
    tester,
  ) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await loadScreenshotFonts(tester);
    final boundary = GlobalKey();
    await setSizeAndPump(tester, const Size(1000, 650));
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ReqVexApp(
          repository: _Repository(),
          transport: _UnusedTransport(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(button('cURL'));
    await tester.pumpAndSettle();
    await capture(tester, boundary, 'curl-menu');
    await tester.tap(button('Import cURL'));
    await tester.pumpAndSettle();
    await capture(tester, boundary, 'curl-import');
    await enter(tester, 'cURL command', 'curl --unknown https://example.test');
    await tester.tap(button('Import'));
    await tester.pumpAndSettle();
    expect(
      find.text('cURL option --unknown is not supported.'),
      findsOneWidget,
    );

    await enter(
      tester,
      'cURL command',
      "curl --json '{\"ok\":true}' https://example.test/api?from=cli",
    );
    await tester.tap(button('Import'));
    await tester.pumpAndSettle();
    expect(input('Request URL'), findsOneWidget);
    expect(button('POST /api, unsaved changes'), findsOneWidget);
    await enter(tester, 'Request URL', 'https://example.test/edited');
    await tester.tap(button('cURL'));
    await tester.pumpAndSettle();
    await tester.tap(button('Copy as cURL'));
    await tester.pumpAndSettle();
    expect(button('cURL copied'), findsOneWidget);
    final copied = CurlRequest.parse(clipboard!);
    expect(copied.uri.toString(), 'https://example.test/edited?from=cli');
    expect(jsonDecode(copied.body), {'ok': true});
    expect(copied.method, 'POST');
  });
}

class _Repository implements WorkspaceRepository {
  @override
  Future<WorkspaceSnapshot> load() async => WorkspaceSnapshot();

  @override
  Future<void> save(WorkspaceSnapshot value) async {}
}

class _UnusedTransport implements RequestTransport {
  @override
  RequestOperation start(RequestData request) =>
      throw StateError('Import and copy must not send HTTP requests.');
}
