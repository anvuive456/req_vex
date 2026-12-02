import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:req_vex/application/collection_import/collection_import.dart';
import 'package:req_vex/application/workspace_repository.dart';
import 'package:req_vex/application/workspace_snapshot.dart';
import 'package:req_vex/data/collection_import/import_strategies.dart';
import 'package:req_vex/data/io_request_transport.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/presentation/req_vex_app.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';

import 'workspace_test.dart' show button, enter, setSizeAndPump;

const _openApi = r'''
openapi: 3.2.0
info:
  title: Catalog API
tags:
  - name: Catalog
  - name: Products
    parent: Catalog
  - name: Stock
    parent: Products
servers:
  - url: ../api/{version}
    variables:
      version:
        default: v1
paths:
  /health:
    get:
      summary: Health check
  /items/{id}:
    parameters:
      - name: id
        in: path
        required: true
        example: A/B
    post:
      summary: Update item
      tags: [Stock, Other]
      parameters:
        - $ref: '#/components/parameters/Filter'
      requestBody:
        content:
          application/json:
            example:
              active: true
components:
  parameters:
    Filter:
      name: filter
      in: query
      example: active
''';

const _postman = r'''
{
  "info": {"name": "Inventory"},
  "variable": [{"key": "host", "value": "https://example.test"}],
  "item": [{"name": "Products", "item": [{"name": "Stock", "item": [
    {
      "name": "Create product",
      "request": {
        "method": "POST",
        "url": {
          "raw": "{{host}}/products?id=1&id=2&omit=1",
          "query": [
            {"key": "id", "value": "1"},
            {"key": "id", "value": "2"},
            {"key": "omit", "value": "1", "disabled": true}
          ]
        },
        "body": {"mode": "raw", "raw": "{\"name\":\"Pen\"}"}
      }
    },
    {"name": "Archive", "item": []}
  ]}]}]
}
''';

void main() {
  test(
    'imports a Postman file with nested requests and active query fields',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'collection-import-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = await File(
        '${directory.path}/collection.json',
      ).writeAsString(_postman);

      final collection = await defaultCollectionImporter.load(
        CollectionImportSource.postman,
        file.path,
      );
      expect(collection.name, 'Inventory');
      final folder = collection.folders.single;
      expect(folder.name, 'Products');
      final stock = folder.folders.single;
      expect(stock.name, 'Stock');
      expect(stock.folders.single.name, 'Archive');
      expect(stock.folders.single.requests, isEmpty);
      final item = stock.requests.single;
      expect(item.name, 'Create product');
      expect(item.request.method, 'POST');
      expect(item.request.uri.queryParametersAll, {
        'id': ['1', '2'],
      });
      expect(jsonDecode(item.request.body), {'name': 'Pen'});
    },
  );

  test(
    'downloads OpenAPI YAML and resolves server URLs against the final location',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (request.uri.path == '/link') {
          await request.response.redirect(Uri(path: '/specs/v1/openapi.yaml'));
        } else {
          request.response.write(_openApi);
          await request.response.close();
        }
      });
      final host = 'http://127.0.0.1:${server.port}';
      final collection = await HttpOverrides.runWithHttpOverrides(
        () => defaultCollectionImporter.load(
          CollectionImportSource.url,
          '$host/link',
        ),
        _RealHttp(),
      );

      expect(collection.name, 'Catalog API');
      expect(collection.requests.single.name, 'Health check');
      final catalog = collection.folders.single;
      expect(catalog.name, 'Catalog');
      final products = catalog.folders.single;
      expect(products.name, 'Products');
      final stock = products.folders.single;
      expect(stock.name, 'Stock');
      final item = stock.requests.single;
      expect(item.name, 'Update item');
      expect(
        item.request.uri.toString(),
        '$host/specs/api/v1/items/A%2FB?filter=active',
      );
      expect(item.request.headers.single.value, 'application/json');
      expect(jsonDecode(item.request.body), {'active': true});
    },
  );

  test('detects pasted OpenAPI and rejects invalid documents', () async {
    final collection = await defaultCollectionImporter.load(
      CollectionImportSource.text,
      _openApi,
    );
    final stock = collection.folders.single.folders.single.folders.single;
    expect(stock.requests.single.request.method, 'POST');
    await expectLater(
      defaultCollectionImporter.load(
        CollectionImportSource.text,
        'unrecognized input',
      ),
      throwsFormatException,
    );
    await expectLater(
      defaultCollectionImporter.load(
        CollectionImportSource.url,
        'file:///openapi.json',
      ),
      throwsFormatException,
    );
  });

  test(
    'imports named OpenAPI samples and builds bodies from schemas',
    () async {
      final collection = await defaultCollectionImporter.load(
        CollectionImportSource.text,
        r"""
openapi: 3.2.0
info:
  title: Sample bodies
paths:
  /sample:
    post:
      requestBody:
        $ref: '#/components/requestBodies/Sample'
  /schema:
    post:
      requestBody:
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/Item'
  /null:
    post:
      requestBody:
        content:
          application/json:
            example: null
            schema: {type: string, default: ignored}
  /form:
    post:
      requestBody:
        content:
          application/x-www-form-urlencoded:
            example: {name: 'a + b', tags: [one, two]}
  /xml:
    post:
      requestBody:
        content:
          application/xml:
            examples:
              sample:
                dataValue: {name: Pen}
                serializedValue: '<item>Pen</item>'
  /health:
    get:
      summary: Health check
components:
  requestBodies:
    Sample:
      content:
        application/vnd.catalog+json:
          examples:
            missing:
              externalValue: example.json
            usable:
              $ref: '#/components/examples/Item'
          schema: {example: {name: Schema}}
  examples:
    Item:
      dataValue: {name: Media, active: false}
  schemas:
    Item:
      allOf:
        - type: object
          properties:
            name: {type: string, example: Pen}
            id: {type: integer, readOnly: true}
        - type: object
          properties:
            enabled: {type: boolean, default: false}
            children:
              type: array
              items:
                $ref: '#/components/schemas/Item'
            tags:
              type: array
              items:
                type: string
                examples: [new]
""",
      );
      final requests = {
        for (final item in collection.requests) item.request.url: item.request,
      };
      final sample = requests['/sample']!;
      expect(sample.bodyMode, RequestBodyMode.json);
      expect(sample.headers.single.value, 'application/vnd.catalog+json');
      expect(jsonDecode(sample.body), {'name': 'Media', 'active': false});
      expect(jsonDecode(requests['/schema']!.body), {
        'name': 'Pen',
        'enabled': false,
        'children': <Object?>[],
        'tags': ['new'],
      });
      expect(requests['/null']!.body, 'null');
      final form = requests['/form']!;
      expect(form.bodyMode, RequestBodyMode.urlEncoded);
      expect(form.bodyFields.map((field) => (field.name, field.value)), [
        ('name', 'a + b'),
        ('tags', 'one'),
        ('tags', 'two'),
      ]);
      expect(requests['/xml']!.body, '<item>Pen</item>');
      expect(requests['/health']!.body, isEmpty);
    },
  );

  testWidgets('imports pasted text into the workspace and persists it', (
    tester,
  ) async {
    final repository = _MemoryRepository();
    await setSizeAndPump(tester, const Size(1000, 680));
    await tester.pumpWidget(
      ReqVexApp(repository: repository, transport: const IoRequestTransport()),
    );
    await tester.pumpAndSettle();
    await tester.tap(button('Import collection'));
    await tester.pumpAndSettle();
    await tester.tap(button('Text'));
    await tester.pumpAndSettle();
    await enter(tester, 'Collection document text', 'invalid');
    await tester.tap(button('Import'));
    await tester.pumpAndSettle();
    expect(
      find.text('Paste a Postman collection or OpenAPI 3 document.'),
      findsOneWidget,
    );
    expect(repository.snapshot.collections, isEmpty);

    await enter(tester, 'Collection document text', _postman);
    await tester.tap(button('Import'));
    await tester.pumpAndSettle();
    expect(button('Expand Products'), findsOneWidget);
    await tester.tap(button('Expand Products'));
    await tester.pumpAndSettle();
    await tester.tap(button('Expand Stock'));
    await tester.pumpAndSettle();
    expect(button('Open Create product'), findsOneWidget);
    final inventory = repository.snapshot.collections.single;
    expect(inventory.name, 'Inventory');
    expect(
      inventory.folders.single.folders.single.folders.single.name,
      'Archive',
    );
    expect(repository.writes, 1);
    await tester.tap(button('Import collection'));
    await tester.pumpAndSettle();
    await tester.tap(button('Text'));
    await tester.pumpAndSettle();
    await enter(tester, 'Collection document text', _openApi);
    await tester.tap(button('Import'));
    await tester.pumpAndSettle();
    for (final folder in ['Catalog', 'Products', 'Stock']) {
      await tester.tap(button('Expand $folder').last);
      await tester.pumpAndSettle();
    }
    await tester.tap(button('Open Update item'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(RequestPanel), matching: button('Body')),
    );
    await tester.pumpAndSettle();
    final editor = tester.widget<CodeEditor>(find.byType(CodeEditor));
    expect(jsonDecode(editor.controller!.text), {'active': true});
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _MemoryRepository implements WorkspaceRepository {
  WorkspaceSnapshot snapshot = WorkspaceSnapshot();
  int writes = 0;

  @override
  Future<WorkspaceSnapshot> load() async => snapshot;

  @override
  Future<void> save(WorkspaceSnapshot value) async {
    snapshot = value;
    writes++;
  }
}

class _RealHttp extends HttpOverrides {}
