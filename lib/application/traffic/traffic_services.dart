import 'dart:typed_data';

import '../../domain/traffic/network_connection.dart';
import 'traffic_capture.dart';

abstract interface class ConnectionMonitor {
  /// Lists open sockets with their owning process.
  Future<List<NetworkConnection>> read();
}

abstract interface class AppIconSource {
  /// Loads icons keyed by application name for the given `pid → name` map.
  /// A null value means the application has no icon.
  Future<Map<String, Uint8List?>> load(Map<int, String> applications);
}

class FileOpenFailure implements Exception {
  const FileOpenFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class FileOpener {
  /// Opens [path] with the system handler. Throws [FileOpenFailure].
  Future<void> open(String path);
}

class TrafficServices {
  const TrafficServices({
    required this.capture,
    required this.connections,
    required this.icons,
    required this.files,
  });

  final TrafficCapture capture;
  final ConnectionMonitor connections;
  final AppIconSource icons;
  final FileOpener files;
}
