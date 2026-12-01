import 'package:flutter/widgets.dart';

import '../application/collection_import/collection_import.dart';
import '../application/request_transport.dart';
import '../application/workspace_repository.dart';
import '../data/collection_import/import_strategies.dart';
import 'theme/vex_theme.dart';
import 'workspace/workspace.dart';

class ReqVexApp extends StatelessWidget {
  const ReqVexApp({
    required this.repository,
    required this.transport,
    this.importer = defaultCollectionImporter,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;
  final CollectionImporter importer;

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
    ),
  );
}
