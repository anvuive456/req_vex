import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/application/request_script.dart';
import 'package:req_vex/application/request_transport.dart';
import 'package:req_vex/application/workspace_repository.dart';
import 'package:req_vex/application/workspace_snapshot.dart';
import 'package:req_vex/domain/field.dart';
import 'package:req_vex/domain/request_data.dart';
import 'package:req_vex/domain/response_data.dart';
import 'package:req_vex/presentation/req_vex_app.dart';
import 'package:req_vex/presentation/workspace/request_panel.dart';

import 'workspace_test.dart' show button, setSizeAndPump;

void main() {
  testWidgets('Send runs Script before and after the HTTP exchange', (
    tester,
  ) async {
    final repository = _Repository();
    final transport = _Transport();
    final runner = _Runner();
    await setSizeAndPump(tester, const Size(1120, 700));
    await tester.pumpWidget(
      ReqVexApp(
        repository: repository,
        transport: transport,
        scriptRunner: runner,
      ),
    );
    await tester.pumpAndSettle();

    expect(button('Scripts'), findsNothing);
    await tester.tap(button('Script'));
    await tester.pumpAndSettle();
    final tab = tester.widget<RequestPanel>(find.byType(RequestPanel)).tab;
    tab.script.text = "console.log('ready')";
    await tester.tap(button('Send request'));
    await tester.pumpAndSettle();
    expect(transport.sent.single.headers.single.value, 'from script');
    expect(tab.data.headers, isEmpty);
    expect(tab.response?.status, 201);
    expect(find.text('before send\nstatus 201'), findsOneWidget);
    expect(repository.snapshot.history.single.request.script, tab.script.text);
    expect(runner.session.closed, isTrue);

    runner.failBefore = true;
    await tester.tap(button('Send request'));
    await tester.pumpAndSettle();
    expect(transport.sent, hasLength(1));
    expect(find.text('Script: failed before send'), findsWidgets);

    runner.failBefore = false;
    runner.failAfter = true;
    await tester.tap(button('Send request'));
    await tester.pumpAndSettle();
    expect(transport.sent, hasLength(2));
    expect(tab.response?.status, 201);
    expect(
      find.text('before send\nAfter response: failed after response'),
      findsOneWidget,
    );

    runner.prepareGate = Completer<void>();
    await tester.tap(button('Send request'));
    await tester.pumpAndSettle();
    await tester.tap(button('Cancel request'));
    await tester.pumpAndSettle();
    runner.prepareGate!.complete();
    await tester.pumpAndSettle();
    expect(transport.sent, hasLength(2));
    expect(runner.session.closed, isTrue);
    expect(tab.scriptOutput, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _Repository implements WorkspaceRepository {
  WorkspaceSnapshot snapshot = WorkspaceSnapshot();

  @override
  Future<WorkspaceSnapshot> load() async => snapshot;

  @override
  Future<void> save(WorkspaceSnapshot value) async {
    snapshot = value;
  }
}

class _Transport implements RequestTransport {
  final sent = <RequestData>[];

  @override
  RequestOperation start(RequestData request) {
    sent.add(request);
    return (
      response: Future.value(
        const ResponseData(
          status: 201,
          reason: 'Created',
          elapsed: Duration.zero,
          bytes: 0,
          body: '',
          headers: [],
          truncated: false,
          isJson: false,
        ),
      ),
      cancel: () {},
    );
  }
}

class _Runner implements RequestScriptRunner {
  bool failBefore = false;
  bool failAfter = false;
  Completer<void>? prepareGate;
  late _Session session;

  @override
  RequestScriptSession open(void Function(String) onLog) =>
      session = _Session(onLog, failBefore, failAfter, prepareGate);
}

class _Session implements RequestScriptSession {
  _Session(this.onLog, this.failBefore, this.failAfter, this.prepareGate);

  final void Function(String) onLog;
  final bool failBefore;
  final bool failAfter;
  final Completer<void>? prepareGate;
  bool closed = false;

  @override
  Future<RequestData> prepare(
    RequestData request,
    Map<String, String> variables,
  ) async {
    await prepareGate?.future;
    if (failBefore) throw const FormatException('failed before send');
    onLog('before send');
    return const RequestData(
      url: 'https://example.test/created',
      headers: [Field('X-Test', 'from script')],
    );
  }

  @override
  Future<void> finish(ResponseData response) async {
    if (failAfter) throw const FormatException('failed after response');
    onLog('status ${response.status}');
  }

  @override
  void close() => closed = true;
}
