import 'package:flutter/widgets.dart';

import '../application/collection_import/collection_import.dart';
import '../application/request_script.dart';
import '../application/request_transport.dart';
import '../application/traffic/traffic_services.dart';
import '../application/workspace_repository.dart';
import '../data/collection_import/import_strategies.dart';
import '../data/traffic/default_traffic_services.dart';
import '../data/webview_request_script_runner.dart';
import 'shell/app_shell.dart';
import 'theme/vex_theme.dart';

/// Composition root for the UI. Defaults are the desktop implementations.
class ReqVexApp extends StatelessWidget {
  const ReqVexApp({
    required this.repository,
    required this.transport,
    this.importer = defaultCollectionImporter,
    this.scriptRunner = const WebViewRequestScriptRunner(),
    this.traffic = defaultTrafficServices,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;
  final CollectionImporter importer;
  final RequestScriptRunner scriptRunner;
  final TrafficServices traffic;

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
    home: AppShell(
      repository: repository,
      transport: transport,
      importer: importer,
      scriptRunner: scriptRunner,
      traffic: traffic,
    ),
  );
}
