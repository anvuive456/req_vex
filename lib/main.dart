import 'dart:async';

import 'package:flutter/widgets.dart';

import 'application/workspace_repository.dart';
import 'di.dart';
import 'presentation/req_vex_app.dart';
import 'presentation/traffic/traffic_view_model.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      setupLocator();
      final trafficModel = locator<TrafficViewModel>();
      await trafficModel.start();
      runApp(createApp(trafficModel: trafficModel));
    },
    (error, stack) => FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    ),
  );
}

Widget createApp({TrafficViewModel? trafficModel}) => ReqVexApp(
  repository: locator<WorkspaceRepository>(),
  trafficModel: trafficModel,
);
