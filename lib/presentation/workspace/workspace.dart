import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';
import 'splitter.dart';
import 'workspace_actions.dart';
import 'workspace_sidebar.dart';
import 'workspace_tabs_view.dart';
import 'workspace_view_model.dart';

/// The Collections or History sidebar beside the open tabs. In compact windows
/// the sidebar opens over the tabs.
class Workspace extends StatelessWidget {
  const Workspace({
    required this.model,
    required this.actions,
    required this.compact,
    super.key,
  });

  static const minSidebarWidth = 180.0;
  static const maxSidebarWidth = 420.0;

  final WorkspaceViewModel model;
  final WorkspaceActions actions;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = model.layout;
      final sidebar = layout.sidebarVisible(compact: compact)
          ? _sidebar(context, constraints.maxWidth)
          : null;
      // The tabs stay at the same tree position in both modes so their state
      // survives resizing across the compact breakpoint.
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact && sidebar != null) sidebar,
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                WorkspaceTabsView(model: model, actions: actions),
                if (compact && sidebar != null) ...[
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: layout.dismissSidebar,
                      child: ColoredBox(color: VexTheme.shell.withAlpha(0x30)),
                    ),
                  ),
                  Positioned(left: 0, top: 0, bottom: 0, child: sidebar),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _sidebar(BuildContext context, double availableWidth) {
    final layout = model.layout;
    // Leave room for the tabs beside a docked sidebar, or a tap target
    // beside the overlay.
    final reserved = compact ? 24 : 360;
    final maxWidth = (availableWidth - Splitter.width - reserved).clamp(
      0.0,
      maxSidebarWidth,
    );
    final minWidth = minSidebarWidth.clamp(0.0, maxWidth);
    double limit(double width) => width.clamp(minWidth, maxWidth);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: limit(layout.sidebarWidth),
          child: WorkspaceSidebar(
            model: model,
            onNewCollection: () => actions.newCollection(context),
            onNewFolder: (parent) => actions.newFolder(context, parent),
            onImportCollection: () => actions.importCollection(context),
            onClearHistory: () => actions.clearHistory(context),
            onDeleteCollection: (collection, isFolder) => actions
                .deleteCollection(context, collection, isFolder: isFolder),
            onDeleteSaved: (collection, request) =>
                actions.deleteSaved(context, collection, request),
          ),
        ),
        Splitter(
          label: 'Resize sidebar',
          onMove: (delta) => layout.changeSidebarWidth(
            limit(limit(layout.sidebarWidth) + delta),
          ),
        ),
      ],
    );
  }
}
