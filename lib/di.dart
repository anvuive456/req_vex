import 'package:get_it/get_it.dart';

import 'application/collection_import/collection_import.dart';
import 'application/request_script.dart';
import 'application/request_transport.dart';
import 'application/traffic/traffic_services.dart';
import 'application/workspace_repository.dart';
import 'data/collection_import/import_strategies.dart';
import 'data/desktop_workspace_file.dart';
import 'data/io_request_transport.dart';
import 'data/json_workspace_repository.dart';
import 'data/traffic/default_traffic_services.dart';
import 'data/webview_request_script_runner.dart';
import 'presentation/traffic/traffic_view_model.dart';

final locator = GetIt.instance;

void setupLocator() {
  locator.registerFactory<WorkspaceRepository>(
    () => JsonWorkspaceRepository(desktopWorkspaceFile),
  );
  locator.registerSingleton<RequestTransport>(const IoRequestTransport());
  locator.registerSingleton<CollectionImporter>(defaultCollectionImporter);
  locator.registerSingleton<RequestScriptRunner>(
    const WebViewRequestScriptRunner(),
  );
  locator.registerSingleton<TrafficServices>(defaultTrafficServices);
  locator.registerFactory<TrafficViewModel>(
    () => TrafficViewModel(locator<TrafficServices>()),
  );
}
