import 'dart:async';

import 'package:flutter/widgets.dart';

import 'data/desktop_workspace_file.dart';
import 'data/io_request_transport.dart';
import 'data/json_workspace_repository.dart';
import 'presentation/req_vex_app.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      runApp(createApp());
    },
    (error, stack) => FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    ),
  );
}

Widget createApp() => ReqVexApp(
  repository: JsonWorkspaceRepository(desktopWorkspaceFile),
  transport: const IoRequestTransport(),
);
