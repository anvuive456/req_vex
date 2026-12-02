import 'package:flutter/widgets.dart';

import '../application/collection_import/collection_import.dart';
import '../application/request_script.dart';
import '../application/request_transport.dart';
import '../application/traffic/traffic_services.dart';
import '../application/workspace_repository.dart';
import '../di.dart';
import 'shell/app_shell.dart';
import 'theme/vex_theme.dart';
import 'traffic/traffic_view_model.dart';

class ReqVexApp extends StatelessWidget {
  const ReqVexApp({
    required this.repository,
    this.transport,
    this.importer,
    this.scriptRunner,
    this.traffic,
    this.trafficModel,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport? transport;
  final CollectionImporter? importer;
  final RequestScriptRunner? scriptRunner;
  final TrafficServices? traffic;
  final TrafficViewModel? trafficModel;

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
      transport: transport ?? locator<RequestTransport>(),
      importer: importer ?? locator<CollectionImporter>(),
      scriptRunner: scriptRunner ?? locator<RequestScriptRunner>(),
      traffic: traffic ?? locator<TrafficServices>(),
      trafficModel: trafficModel,
    ),
  );
}
