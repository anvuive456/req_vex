import '../../application/traffic/traffic_services.dart';
import '../system_file_opener.dart';
import 'mitm_traffic_capture.dart';
import 'system_app_icon_source.dart';
import 'system_connection_monitor.dart';

const defaultTrafficServices = TrafficServices(
  capture: MitmTrafficCapture(),
  connections: SystemConnectionMonitor(),
  icons: SystemAppIconSource(),
  files: SystemFileOpener(),
);
