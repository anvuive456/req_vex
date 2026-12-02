import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'request_tab.dart';
import 'workspace_actions.dart';

/// Cmd (macOS) or Ctrl shortcuts for New, Save, Send and Close.
class WorkspaceShortcuts extends StatelessWidget {
  const WorkspaceShortcuts({
    required this.actions,
    required this.enabled,
    required this.child,
    super.key,
  });

  final WorkspaceActions actions;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final model = actions.model;
    final active = model.activeTab;
    final tab = active is RequestTab ? active : null;
    final meta = Platform.isMacOS;
    SingleActivator key(LogicalKeyboardKey key) =>
        SingleActivator(key, meta: meta, control: !meta);
    return CallbackShortcuts(
      bindings: !enabled
          ? const {}
          : {
              key(LogicalKeyboardKey.keyN): model.newRequest,
              key(LogicalKeyboardKey.keyS): () {
                if (tab != null) unawaited(actions.save(context, tab));
              },
              key(LogicalKeyboardKey.enter): () {
                if (tab != null) unawaited(model.send(tab));
              },
              key(LogicalKeyboardKey.keyW): () {
                if (active != null) unawaited(actions.close(context, active));
              },
            },
      child: child,
    );
  }
}
