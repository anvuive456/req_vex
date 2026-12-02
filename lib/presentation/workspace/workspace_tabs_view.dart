import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../controls/vex_button.dart';
import 'collection_details.dart';
import 'empty_panel.dart';
import 'request_editor.dart';
import 'request_tab.dart';
import 'workspace_actions.dart';
import 'workspace_tab.dart';
import 'workspace_tab_bar.dart';
import 'workspace_view_model.dart';

/// The tab strip and the content of the active tab.
class WorkspaceTabsView extends StatelessWidget {
  const WorkspaceTabsView({
    required this.model,
    required this.actions,
    super.key,
  });

  final WorkspaceViewModel model;
  final WorkspaceActions actions;

  @override
  Widget build(BuildContext context) {
    final active = model.activeTab;
    return Column(
      children: [
        WorkspaceTabBar(
          tabs: model.tabs,
          active: active,
          onSelect: model.selectTab,
          onClose: (tab) => actions.close(context, tab),
          onNewRequest: model.newRequest,
        ),
        Expanded(child: active == null ? _empty() : _content(active)),
      ],
    );
  }

  Widget _empty() => EmptyPanel(
    title: 'No open tabs',
    detail:
        'Open a collection or request from the sidebar, or start a new request',
    action: VexButton(
      label: 'New request',
      glyph: LucideIcons300.plus,
      primary: true,
      onPress: model.newRequest,
      child: const Text('New request'),
    ),
  );

  Widget _content(WorkspaceTab active) => Stack(
    fit: StackFit.expand,
    children: [
      // Collection drafts stay mounted so switching tabs keeps their edits.
      for (final details in model.tabs.whereType<CollectionTab>())
        Visibility(
          key: ObjectKey(details),
          visible: identical(details, active),
          maintainState: true,
          child: CollectionDetails(
            collection: details.collection,
            onEdited: () => model.editCollection(details),
            onSave: (name, settings) =>
                model.saveCollectionSettings(details, name, settings),
          ),
        ),
      if (active is RequestTab)
        RequestEditor(
          key: ObjectKey(active),
          tab: active,
          model: model,
          actions: actions,
        ),
    ],
  );
}
