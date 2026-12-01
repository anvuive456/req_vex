import 'dart:convert';

import 'package:flutter/gestures.dart';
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

import 'workspace_test.dart' show button, enter, setSizeAndPump;

void main() {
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
      await setSizeAndPump(tester, const Size(1000, 680));
      await tester.pumpWidget(
        ReqVexApp(repository: repository, transport: transport),
      );
      await tester.pumpAndSettle();

      Future<void> press(String label) async {
        await tester.tap(button(label));
        await tester.pumpAndSettle();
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
      await enter(tester, 'Collection variables', 'base=https://default.test');
      await press('Environments');
      await press('Add environment');
      expect(button('Details Catalog, unsaved changes'), findsOneWidget);
      await enter(tester, 'Environment name', 'Staging');
      await enter(
        tester,
        'Environment variables',
        'base=https://staging.test\ntoken=staging-token',
      );
      await press('Authorization');
      await press('Bearer token');
      await enter(tester, 'Token', '{{token}}');
      await press('Save settings');
      expect(find.text('Settings saved.'), findsOneWidget);
      expect(button('Details Catalog'), findsOneWidget);
      final saved = (await repository.load()).collections.single.settings;
      expect(saved.activeEnvironment, 'Staging');
      expect(saved.description, 'Catalog endpoints');

      await press('Close Catalog');
      await press('Expand Products');
      await press('Open List products');
      await press('Send request');
      final request = transport.sent.single;
      expect(request.url, 'https://staging.test/products');
      expect(request.headers.single.value, 'Bearer staging-token');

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
