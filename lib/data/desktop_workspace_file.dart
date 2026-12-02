import 'dart:io';

import 'package:flutter/services.dart';

/// The per-user `Req Vex` data directory.
Future<Directory> desktopDataDirectory() async {
  final String? base;
  if (Platform.isMacOS) {
    base = await const MethodChannel(
      'req_vex/storage',
    ).invokeMethod<String>('applicationSupport');
  } else {
    base =
        Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['APPDATA'] ??
        Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'];
  }
  if (base == null) {
    throw StateError('Application data folder is unavailable.');
  }
  return Directory('$base${Platform.pathSeparator}Req Vex');
}

Future<File> desktopWorkspaceFile() async => File(
  '${(await desktopDataDirectory()).path}${Platform.pathSeparator}workspace.json',
);
