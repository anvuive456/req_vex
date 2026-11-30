import 'package:flutter/widgets.dart';

import '../application/request_transport.dart';
import '../application/workspace_repository.dart';
import 'theme/vex_theme.dart';
import 'workspace/workspace.dart';

class ReqVexApp extends StatelessWidget {
  const ReqVexApp({
    required this.repository,
    required this.transport,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;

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
    home: Workspace(repository: repository, transport: transport),
  );
}
