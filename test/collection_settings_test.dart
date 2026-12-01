import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/application/collection_request_context.dart';
import 'package:req_vex/application/request_transport.dart';
import 'package:req_vex/application/workspace_repository.dart';
import 'package:req_vex/application/workspace_snapshot.dart';
import 'package:req_vex/data/workspace_json_codec.dart';
import 'package:req_vex/domain/collection_settings.dart';
import 'package:req_vex/domain/field.dart';
import 'package:req_vex/domain/request_collection.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/domain/response_data.dart';
import 'package:req_vex/domain/saved_request.dart';
import 'package:req_vex/presentation/req_vex_app.dart';
import 'package:req_vex/presentation/theme/vex_theme.dart';
import 'package:req_vex/presentation/workspace/collection_details.dart';
import 'package:req_vex/presentation/workspace/field_table.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';

import 'workspace_test.dart' show button, enter, input, setSizeAndPump;

void main() {
  test('tracks which effective variables come from the active environment', () {
    final root = RequestCollection(
      'root',
      'Root',
      [],
      [],
      const CollectionSettings(
        variables: {'same': 'collection'},
        environments: {
          'dev': {'same': 'root dev', 'token': 'dev token', 'shadowed': 'old'},
          'prod': {'prodOnly': 'other'},
        },
        activeEnvironment: 'dev',
      ),
    );
    final folder = RequestCollection(
      'folder',
      'Folder',
      [],
      [],
      const CollectionSettings(variables: {'shadowed': 'folder'}),
    );
    final result = CollectionRequestContext.variableContextFor([root, folder]);
    expect(result.values, {
      'same': 'root dev',
      'token': 'dev token',
      'shadowed': 'folder',
    });
    expect(result.environmentNames, {'same', 'token'});
  });

  test('omits inherited auth with blank or undefined credentials', () {
    for (final auth in const [
      CollectionAuth(type: CollectionAuthType.bearer, value: ' '),
      CollectionAuth(type: CollectionAuthType.bearer, value: '{{missing}}'),
      CollectionAuth(type: CollectionAuthType.basic),
      CollectionAuth(
        type: CollectionAuthType.apiKeyHeader,
        key: 'X-Api-Key',
        value: '',
      ),
      CollectionAuth(
        type: CollectionAuthType.apiKeyQuery,
        key: 'api_key',
        value: '{{missing}}',
      ),
    ]) {
      final path = [
        RequestCollection(
          'root',
          'Root',
          [],
          [],
          CollectionSettings(auth: auth),
        ),
      ];
      final result = CollectionRequestContext.resolve(
        const RequestData(
          url: 'https://example.test/items?sort=name',
          headers: [Field('X-Request-Id', '1')],
        ),
        path,
      );
      expect(result.headers.single.name, 'X-Request-Id');
      expect(result.uri.queryParameters, {'sort': 'name'});
      expect(
        () => CollectionRequestContext.resolve(
          const RequestData(url: 'https://example.test/{{missing}}'),
          path,
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'resolves inherited auth, preserves explicit headers and detects cycles',
    () {
      final root = RequestCollection(
        'root',
        'Root',
        [],
        [],
        const CollectionSettings(
          variables: {
            'host': 'https://example.test',
            'key': 'abc',
            'cycle': '{{cycle}}',
          },
          auth: CollectionAuth(
            type: CollectionAuthType.apiKeyQuery,
            key: 'api_key',
            value: '{{key}}',
          ),
        ),
      );

      final request = CollectionRequestContext.resolve(
        const RequestData(url: '{{host}}/items'),
        [root],
      );
      expect(request.uri.queryParameters, {'api_key': 'abc'});
      expect(
        () => CollectionRequestContext.resolve(
          const RequestData(url: '{{cycle}}'),
          [root],
        ),
        throwsFormatException,
      );

      final folder = RequestCollection(
        'folder',
        'Folder',
        [],
        [],
        const CollectionSettings(
          auth: CollectionAuth(
            type: CollectionAuthType.basic,
            key: 'reader',
            value: '{{key}}',
          ),
        ),
      );
      final basic = CollectionRequestContext.resolve(
        const RequestData(url: '{{host}}/items'),
        [root, folder],
      );
      expect(
        basic.headers.single.value,
        'Basic ${base64Encode(utf8.encode('reader:abc'))}',
      );
      final explicit = CollectionRequestContext.resolve(
        const RequestData(
          url: '{{host}}/items',
          headers: [Field('authorization', 'Custom')],
        ),
        [root, folder],
      );
      expect(explicit.headers.single.value, 'Custom');
    },
  );

  testWidgets(
    'saves collection settings and sends a nested request with the active environment',
    (tester) async {
      final repository = _Repository();
      final transport = _Transport();
      await setSizeAndPump(tester, const Size(1280, 680));
      await tester.pumpWidget(
        ReqVexApp(repository: repository, transport: transport),
      );
      await tester.pumpAndSettle();

      Future<void> press(String label) async {
        await tester.tap(button(label));
        await tester.pumpAndSettle();
      }

      void expectFullWidthTable() {
        final panel = tester.getRect(find.byType(CollectionDetails));
        final table = tester.getRect(find.byType(FieldTable));
        expect(table.left, panel.left);
        expect(table.right, panel.right);
      }

      await tester.tap(
        button('Collapse Catalog'),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await press('Collection details');
      await enter(tester, 'Description', 'Catalog endpoints');
      await press('Variables');
      expectFullWidthTable();
      await press('Add variable');
      await enter(tester, 'Collection variable 1 name', 'base');
      await enter(
        tester,
        'Collection variable 1 value',
        'https://default.test',
      );
      final valueField = find.descendant(
        of: input('Collection variable 1 value'),
        matching: find.byType(EditableText),
      );
      final editable = tester.widget<EditableText>(valueField);
      await tester.dragFrom(
        tester.getTopLeft(valueField) + const Offset(2, 8),
        const Offset(85, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(editable.controller.selection.isCollapsed, isFalse);
      expect(editable.selectionColor, isNot(VexTheme.active));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(
        editable.controller.selection.textInside(editable.controller.text),
        'https://default.test',
      );
      await press('Add variable');
      await enter(tester, 'Collection variable 2 name', 'base');
      await press('Save settings');
      expect(
        find.textContaining('Collection variables, row 2'),
        findsOneWidget,
      );
      await press('Remove collection variable 2');
      await press('Environments');
      await press('Add environment');
      expectFullWidthTable();
      expect(button('Details Catalog, unsaved changes'), findsOneWidget);
      await enter(tester, 'Environment name', 'Staging');
      await press('Add variable');
      await enter(tester, 'Environment variable 1 name', 'base');
      await enter(
        tester,
        'Environment variable 1 value',
        'https://staging.test',
      );
      await press('Add variable');
      await enter(tester, 'Environment variable 2 name', 'token');
      await enter(tester, 'Environment variable 2 value', 'staging-token');
      await press('Authorization');
      await press('Bearer token');
      await enter(tester, 'Token', '{{token}}');
      await press('Save settings');
      expect(find.text('Settings saved.'), findsOneWidget);
      expect(button('Details Catalog'), findsOneWidget);
      final saved = (await repository.load()).collections.single.settings;
      expect(saved.activeEnvironment, 'Staging');
      expect(saved.description, 'Catalog endpoints');
      expect(saved.variables, {'base': 'https://default.test'});
      expect(saved.environments['Staging'], {
        'base': 'https://staging.test',
        'token': 'staging-token',
      });

      await press('Close Catalog');
      await press('Expand Products');
      await press('Open List products');
      await enter(tester, 'Request URL', '{{ba}}/products');
      final url = find.descendant(
        of: input('Request URL'),
        matching: find.byType(EditableText),
      );
      final urlController = tester.widget<EditableText>(url).controller;
      urlController.selection = const TextSelection.collapsed(offset: 4);
      await tester.pumpAndSettle();
      final suggestion = button('base, https://staging.test');
      expect(suggestion, findsOneWidget);
      expect(
        tester
            .getTopLeft(
              find.descendant(of: suggestion, matching: find.text('base')),
            )
            .dx,
        lessThan(
          tester
              .getTopLeft(
                find.descendant(
                  of: suggestion,
                  matching: find.text('https://staging.test'),
                ),
              )
              .dx,
        ),
      );
      await press('base, https://staging.test');
      expect(urlController.text, '{{base}}/products');
      expect(urlController.selection.baseOffset, 8);
      expect(
        urlController
            .buildTextSpan(context: tester.element(url), withComposing: false)
            .children
            ?.any(
              (span) =>
                  span is TextSpan &&
                  span.text == '{{base}}' &&
                  span.style?.color == VexTheme.accent,
            ),
        isTrue,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(RequestPanel),
          matching: button('Body'),
        ),
      );
      await tester.pumpAndSettle();
      await enter(tester, 'Raw request body', '{{');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final body = find.descendant(
        of: input('Raw request body'),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(body).controller.text, '{{token}}');
      await press('Send request');
      final request = transport.sent.single;
      expect(request.url, 'https://staging.test/products');
      expect(request.headers.single.value, 'Bearer staging-token');
      expect(request.body, 'staging-token');

      final history = (await repository.load()).history.single;
      expect(history.request.url, '{{base}}/products');
      expect(history.request.headers, isEmpty);
      expect(history.collectionId, 'products');
      await press('History');
      await press('GET {{base}}/products, 200');
      await press('Send request');
      expect(transport.sent.last.headers.single.value, 'Bearer staging-token');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _Repository implements WorkspaceRepository {
  static const _codec = WorkspaceJsonCodec();
  String _json = _codec.encode(
    WorkspaceSnapshot(
      collections: [
        RequestCollection('catalog', 'Catalog', [], [
          RequestCollection('products', 'Products', [
            SavedRequest(
              'list',
              'List products',
              const RequestData(url: '{{base}}/products'),
            ),
          ]),
        ]),
      ],
    ),
  );

  @override
  Future<WorkspaceSnapshot> load() async => _codec.decode(_json);

  @override
  Future<void> save(WorkspaceSnapshot value) async {
    _json = _codec.encode(value);
  }
}

class _Transport implements RequestTransport {
  final sent = <RequestData>[];

  @override
  RequestOperation start(RequestData request) {
    sent.add(request);
    return (
      cancel: () {},
      response: Future.value(
        const ResponseData(
          status: 200,
          reason: 'OK',
          elapsed: Duration.zero,
          bytes: 0,
          body: '',
          headers: [],
          truncated: false,
          isJson: false,
        ),
      ),
    );
  }
}
