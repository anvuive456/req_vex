import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../application/traffic/traffic_services.dart';

/// Reads application icons through the macOS runner channel, or in a single
/// PowerShell batch on Windows.
class SystemAppIconSource implements AppIconSource {
  const SystemAppIconSource();

  static const _channel = MethodChannel('req_vex/traffic_icons');

  static const _windowsScript = r'''
Add-Type -AssemblyName System.Drawing
foreach ($processId in @(PROCESS_IDS)) {
  try {
    $path = (Get-Process -Id $processId -ErrorAction Stop).Path
    if (!$path) { continue }
    $icon = [Drawing.Icon]::ExtractAssociatedIcon($path)
    if (!$icon) { continue }
    $bitmap = $icon.ToBitmap()
    $stream = New-Object IO.MemoryStream
    try {
      $bitmap.Save($stream, [Drawing.Imaging.ImageFormat]::Png)
      Write-Output ("{0}:{1}" -f $processId,[Convert]::ToBase64String($stream.ToArray()))
    } finally { $stream.Dispose(); $bitmap.Dispose(); $icon.Dispose() }
  } catch { continue }
}
''';

  @override
  Future<Map<String, Uint8List?>> load(Map<int, String> applications) async {
    if (applications.isEmpty) return const {};
    if (Platform.isMacOS) return _loadMacOS(applications);
    if (Platform.isWindows) return _loadWindows(applications);
    return const {};
  }

  static Future<Map<String, Uint8List?>> _loadMacOS(
    Map<int, String> applications,
  ) async => {
    for (final MapEntry(key: pid, value: app) in applications.entries)
      app: await _channel.invokeMethod<Uint8List>('icon', pid),
  };

  static Future<Map<String, Uint8List?>> _loadWindows(
    Map<int, String> applications,
  ) async {
    final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    final result = await Process.run(
      '$root/System32/WindowsPowerShell/v1.0/powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        _windowsScript.replaceFirst('PROCESS_IDS', applications.keys.join(',')),
      ],
    );
    final icons = <String, Uint8List?>{
      for (final app in applications.values) app: null,
    };
    for (final line in const LineSplitter().convert(result.stdout as String)) {
      final separator = line.indexOf(':');
      if (separator < 1) continue;
      final app = applications[int.tryParse(line.substring(0, separator))];
      if (app != null) icons[app] = base64Decode(line.substring(separator + 1));
    }
    return icons;
  }
}
