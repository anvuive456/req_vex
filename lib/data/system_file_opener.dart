import 'dart:io';

import '../application/traffic/traffic_services.dart';

/// Opens files with Explorer on Windows and `open` on macOS.
class SystemFileOpener implements FileOpener {
  const SystemFileOpener();

  @override
  Future<void> open(String path) async {
    final file = File(path);
    if (!await file.exists()) return;
    try {
      await Process.run(Platform.isWindows ? 'explorer.exe' : '/usr/bin/open', [
        file.absolute.path,
      ]);
    } on ProcessException catch (error) {
      throw FileOpenFailure(error.message);
    }
  }
}
