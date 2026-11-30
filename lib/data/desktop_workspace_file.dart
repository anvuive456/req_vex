import 'dart:io';

import 'package:flutter/services.dart';

Future<File> desktopWorkspaceFile() async {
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
  final separator = Platform.pathSeparator;
  return File('$base${separator}Req Vex${separator}workspace.json');
}
