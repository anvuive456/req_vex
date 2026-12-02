import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:req_vex/application/workspace_repository.dart';
import 'package:req_vex/application/workspace_snapshot.dart';
import 'package:req_vex/data/io_request_transport.dart';
import 'package:req_vex/data/workspace_json_codec.dart';
import 'package:req_vex/domain/history_entry.dart';
import 'package:req_vex/domain/request_collection.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/presentation/controls/code_text_field.dart';
import 'package:req_vex/presentation/req_vex_app.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import 'workspace_test.dart' show button, enter, input, setSizeAndPump;

void main() {
  testWidgets('switches request body modes and preserves both drafts', (
    tester,
  ) async {
    final repository = _JsonMemoryRepository();
    await repository.save(
      WorkspaceSnapshot(collections: [RequestCollection('catalog', 'Catalog')]),
    );
    await setSizeAndPump(tester, const Size(1280, 720));
    await tester.pumpWidget(
      ReqVexApp(repository: repository, transport: const IoRequestTransport()),
    );
    await tester.pumpAndSettle();

    Future<void> press(String label) async {
      await tester.tap(button(label));
      await tester.pumpAndSettle();
    }

    Future<void> select(String current, String next) async {
      await press('Request body type, $current');
      await press(next);
    }

    final panel = find.byType(RequestPanel);
    await tester.tap(find.descendant(of: panel, matching: button('Body')));
    await tester.pumpAndSettle();
    final raw = input('Raw request body');
    final rawRect = tester.getRect(raw);
    final panelRect = tester.getRect(panel);
    expect(rawRect.left, panelRect.left);
    expect(rawRect.right, panelRect.right);
    expect(tester.widget<CodeTextField>(raw).lineNumbers, isTrue);
    final dropdown = tester.getRect(button('Request body type, Raw'));
    expect(rawRect.contains(dropdown.bottomLeft), isTrue);
    await enter(tester, 'Raw request body', '{"draft":true}');
    await select('Raw', 'JSON');
    expect(
      tester.widget<CodeEditor>(find.byType(CodeEditor)).controller!.text,
      '{"draft":true}',
    );
    await select('JSON', 'Form Data');
    expect(input('body field 1 key'), findsOneWidget);
    await enter(tester, 'body field 1 key', 'tag');
    await enter(tester, 'body field 1 value', 'a + b');
    expect(input('body field 2 key'), findsOneWidget);
    await press('Enable body field 1');
    await select('Form Data', 'URL Encoded');
    expect(find.text('a + b'), findsOneWidget);

    await enter(tester, 'Request URL', 'https://example.test/items');
    await press('Save request');
    await enter(tester, 'Request name', 'Save body mode');
    await press('Save');
    final saved =
        (await repository.load()).collections.single.requests.single.request;
    expect(saved.bodyMode, RequestBodyMode.urlEncoded);
    expect(saved.bodyFields.single.name, 'tag');
    expect(saved.bodyFields.single.value, 'a + b');
    expect(saved.bodyFields.single.enabled, isFalse);
    expect(encodeFormFields(saved.bodyFields), isEmpty);
    expect(saved.body, '{"draft":true}');
  });

  testWidgets('sidebar lists scroll horizontally and vertically', (
    tester,
  ) async {
    final repository = _JsonMemoryRepository();
    final longName = List.filled(8, 'LongName').join(' ');
    await repository.save(
      WorkspaceSnapshot(
        collections: [
          for (var index = 0; index < 30; index++)
            RequestCollection('collection-$index', '$index $longName'),
        ],
        history: [
          for (var index = 0; index < 30; index++)
            HistoryEntry(
              RequestData(
                url: 'https://example.test/$index/${'request-' * 12}end',
              ),
              DateTime(2026),
              200,
            ),
        ],
      ),
    );
    await setSizeAndPump(tester, const Size(1000, 680));
    await tester.pumpWidget(
      ReqVexApp(repository: repository, transport: const IoRequestTransport()),
    );
    await tester.pumpAndSettle();

    Future<void> verifyScrollAxes() async {
      final finder = find.byType(TableView);
      final table = tester.widget<TableView>(finder);
      final horizontal = table.horizontalDetails.controller!;
      final vertical = table.verticalDetails.controller!;
      await tester.drag(finder, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(horizontal.offset, greaterThan(0));
      await tester.drag(finder, const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(vertical.offset, greaterThan(0));
      expect(horizontal.offset, greaterThan(0));
    }

    await verifyScrollAxes();
    await tester.tap(button('History'));
    await tester.pumpAndSettle();
    await verifyScrollAxes();
  });

  testWidgets('collection details reuse their tab and preserve the draft', (
    tester,
  ) async {
    final repository = _JsonMemoryRepository();
    await repository.save(
      WorkspaceSnapshot(
        collections: [
          RequestCollection('catalog', 'Catalog', [], [
            RequestCollection('products', 'Products'),
          ]),
        ],
      ),
    );
    await setSizeAndPump(tester, const Size(1000, 680));
    await tester.pumpWidget(
      ReqVexApp(repository: repository, transport: const IoRequestTransport()),
    );
    await tester.pumpAndSettle();

    Future<void> press(String label) async {
      await tester.tap(button(label));
      await tester.pumpAndSettle();
    }

    await _rightClick(tester, 'Collapse Catalog');
    await press('Collection details');
    expect(button('Details Catalog'), findsOneWidget);
    await enter(tester, 'Description', 'Local draft');
    expect(button('Details Catalog, unsaved changes'), findsOneWidget);
    await _rightClick(tester, 'Expand Products');
    await press('Folder details');
    expect(button('Details Products'), findsOneWidget);
    expect(find.text('Local draft'), findsNothing);

    await press('GET Untitled');
    expect(button('Send request'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await _rightClick(tester, 'Collapse Catalog');
      await press('Collection details');
      expect(button('Details Catalog, unsaved changes'), findsOneWidget);
      expect(find.text('Local draft'), findsOneWidget);
    }

    await enter(tester, 'Name', 'Updated catalog');
    await press('Save settings');
    expect(button('Details Updated catalog'), findsOneWidget);
    expect(button('Details Updated catalog, unsaved changes'), findsNothing);
    await press('Close Updated catalog');
    expect(button('Details Updated catalog'), findsNothing);
    expect(find.text('Name'), findsOneWidget);

    await _rightClick(tester, 'Collapse Updated catalog');
    await press('Delete collection');
    await press('Delete');
    expect(button('Details Products'), findsNothing);
    expect(button('Send request'), findsOneWidget);
  });

  testWidgets(
    'opens collection and folder actions with the secondary mouse button',
    (tester) async {
      final repository = _JsonMemoryRepository();
      await setSizeAndPump(tester, const Size(1000, 680));
      await tester.pumpWidget(
        ReqVexApp(
          repository: repository,
          transport: const IoRequestTransport(),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> press(String label) async {
        await tester.tap(button(label));
        await tester.pumpAndSettle();
      }

      await press('New collection');
      await enter(tester, 'Collection name', 'Catalog');
      await press('Create');
      expect(button('New folder in Catalog'), findsNothing);
      expect(button('Delete Catalog'), findsNothing);
      await _rightClick(tester, 'Collapse Catalog');
      expect(button('Delete collection'), findsOneWidget);
      expect(button('Collapse'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(button('Delete collection'), findsNothing);
      expect(button('Collapse Catalog'), findsOneWidget);

      await _rightClick(tester, 'Collapse Catalog');
      await press('New folder');
      await enter(tester, 'Folder name', 'Products');
      await press('Create');
      await _rightClick(tester, 'Collapse Products');
      await press('Delete folder');
      expect(find.text('Delete folder?'), findsOneWidget);
      await press('Delete');
      expect((await repository.load()).collections.single.folders, isEmpty);

      await press('HTTP method, GET');
      await press('POST');
      expect(button('HTTP method, POST'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('creates nested folders, saves requests and restores the tree', (
    tester,
  ) async {
    final repository = _JsonMemoryRepository();
    Widget app() => ReqVexApp(
      repository: repository,
      transport: const IoRequestTransport(),
    );
    await setSizeAndPump(tester, const Size(1000, 680));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    Future<void> press(String label) async {
      await tester.tap(button(label));
      await tester.pumpAndSettle();
    }

    await press('New collection');
    await enter(tester, 'Collection name', 'Catalog');
    await press('Create');
    await _rightClick(tester, 'Collapse Catalog');
    await press('New folder');
    await enter(tester, 'Folder name', 'Products');
    await press('Create');
    await _rightClick(tester, 'Collapse Products');
    await press('New folder');
    await enter(tester, 'Folder name', 'Details');
    await press('Create');

    await enter(tester, 'Request URL', 'https://example.test/product');
    await press('Save request');
    await enter(tester, 'Request name', 'Find product');
    await press('Catalog / Products / Details');
    await press('Save');

    await enter(tester, 'Request URL', 'https://example.test/detail');
    await press('Save request');
    final root = (await repository.load()).collections.single;
    expect(root.requests, isEmpty);
    final folder = root.folders.single.folders.single;
    expect(folder.requests.single.request.url, 'https://example.test/detail');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(button('Expand Products'), findsOneWidget);
    expect(button('Open Find product'), findsNothing);

    await enter(tester, 'Filter collections', 'detail');
    expect(button('Open Find product'), findsOneWidget);
    expect(button('Delete Find product'), findsNothing);
    await _rightClick(tester, 'Open Find product');
    await press('Open request');
    expect(button('Close Find product'), findsOneWidget);
    await _rightClick(tester, 'Open Find product');
    await press('Delete request');
    expect(find.text('Delete saved request?'), findsOneWidget);
    await press('Cancel');
    expect(button('Open Find product'), findsOneWidget);
    await _rightClick(tester, 'Collapse Products');
    await press('Delete folder');
    expect(find.text('Delete folder?'), findsOneWidget);
    await press('Delete');
    final updated = (await repository.load()).collections.single;
    expect(updated.name, 'Catalog');
    expect(updated.folders, isEmpty);
    expect(button('Open Find product'), findsNothing);

    await press('Close Find product');
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _rightClick(WidgetTester tester, String label) async {
  await tester.tap(
    button(label),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await tester.pumpAndSettle();
}

class _JsonMemoryRepository implements WorkspaceRepository {
  final _codec = const WorkspaceJsonCodec();
  var _contents = '{"collections":[],"history":[]}';

  @override
  Future<WorkspaceSnapshot> load() async => _codec.decode(_contents);

  @override
  Future<void> save(WorkspaceSnapshot snapshot) async {
    _contents = _codec.encode(snapshot);
  }
}
