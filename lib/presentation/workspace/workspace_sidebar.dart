import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/request_collection.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'collection_tree.dart';
import 'history_list.dart';
import 'rail_note.dart';
import 'workspace_view_model.dart';

/// The Collections or History sidebar: heading actions, filter, and list.
class WorkspaceSidebar extends StatelessWidget {
  const WorkspaceSidebar({
    super.key,
    required this.model,
    required this.onNewCollection,
    required this.onNewFolder,
    required this.onImportCollection,
    required this.onClearHistory,
    required this.onDeleteCollection,
    required this.onDeleteSaved,
  });

  final WorkspaceViewModel model;
  final VoidCallback onNewCollection;
  final VoidCallback onImportCollection;
  final VoidCallback onClearHistory;
  final ValueChanged<RequestCollection> onNewFolder;
  final void Function(RequestCollection collection, bool isFolder)
  onDeleteCollection;
  final void Function(RequestCollection collection, SavedRequest request)
  onDeleteSaved;

  @override
  Widget build(BuildContext context) {
    final snapshot = model.snapshot;
    final showHistory = model.showHistory;
    final storageError = model.storageError;
    return ColoredBox(
      color: VexTheme.rail,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: VexTheme.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    showHistory ? 'History' : 'Collections',
                    style: VexTheme.text(weight: FontWeight.w500, size: 14),
                  ),
                ),
                if (!showHistory) ...[
                  VexButton(
                    label: 'Import collection',
                    glyph: LucideIcons300.download,
                    onPress: snapshot == null ? null : onImportCollection,
                  ),
                  VexButton(
                    label: 'New collection',
                    glyph: LucideIcons300.plus,
                    onPress: snapshot == null ? null : onNewCollection,
                  ),
                ] else if (snapshot?.history.isNotEmpty == true)
                  VexButton(
                    label: 'Clear history',
                    glyph: LucideIcons300.trash2,
                    onPress: onClearHistory,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: VexInput(
              controller: model.filter.search,
              label: showHistory ? 'Filter history' : 'Filter collections',
              hint: showHistory ? 'Filter history' : 'Filter collections',
              onChanged: model.filterChanged,
            ),
          ),
          Expanded(
            child: snapshot == null
                ? storageError == null
                      ? const RailNote('Opening local workspace…')
                      : Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                storageError,
                                style: VexTheme.text(color: VexTheme.error),
                              ),
                              const SizedBox(height: 8),
                              VexButton(
                                label: 'Retry',
                                outline: true,
                                onPress: model.openStore,
                              ),
                            ],
                          ),
                        )
                : showHistory
                ? HistoryList(
                    entries: model.filteredHistory,
                    filtering: model.filter.isFiltering,
                    onOpen: model.openHistory,
                  )
                : CollectionTree(
                    model: model,
                    onNewFolder: onNewFolder,
                    onDeleteCollection: onDeleteCollection,
                    onDeleteSaved: onDeleteSaved,
                  ),
          ),
        ],
      ),
    );
  }
}
