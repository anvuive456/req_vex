import 'dart:async';

import 'package:req_vex/di.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setupLocator();
  await testMain();
}
