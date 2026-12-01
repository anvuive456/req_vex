import 'package:flutter/widgets.dart';

import '../application/collection_import/collection_import.dart';
import '../application/request_script.dart';
import '../application/request_transport.dart';
import '../application/workspace_repository.dart';
import '../data/collection_import/import_strategies.dart';
import '../data/webview_request_script_runner.dart';
import 'theme/vex_theme.dart';
import 'workspace/workspace.dart';

class ReqVexApp extends StatelessWidget {
  const ReqVexApp({
    required this.repository,
    required this.transport,
    this.importer = defaultCollectionImporter,
    this.scriptRunner = const WebViewRequestScriptRunner(),
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;
  final CollectionImporter importer;
  final RequestScriptRunner scriptRunner;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Req Vex',
    color: VexTheme.shell,
    debugShowCheckedModeBanner: false,
    textStyle: VexTheme.text(),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: Workspace(
      repository: repository,
      transport: transport,
      importer: importer,
      scriptRunner: scriptRunner,
    ),
  );
}
