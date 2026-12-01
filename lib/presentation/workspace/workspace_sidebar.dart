import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../../domain/request_collection.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../controls/vex_context_menu.dart';
import '../controls/vex_input.dart';
import '../controls/vex_menu.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'rail_note.dart';
import 'request_tab.dart';
import 'workspace_tab.dart';
import 'workspace_view_model.dart';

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
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: VexTheme.rail,
        border: Border(right: BorderSide(color: VexTheme.line)),
      ),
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
              controller: model.search,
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
                ? _historyList()
                : _collectionList(),
          ),
        ],
      ),
    );
  }

  Widget _historyList() {
    final entries = model.filteredHistory;
    if (entries.isEmpty) {
      return RailNote(
        model.isFiltering
            ? 'No matching requests'
            : 'Sent requests appear here',
      );
    }
    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final at = entry.at.toLocal();
        final time =
            '${at.month.toString().padLeft(2, '0')}/${at.day.toString().padLeft(2, '0')}  ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
        return VexButton(
          height: 48,
          label:
              '${entry.request.method} ${entry.request.url}, ${entry.status ?? 'failed'}',
          padding: const EdgeInsets.symmetric(horizontal: 4),
          onPress: () => model.openHistory(entry),
          child: SizedBox(
            width: 212,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: MethodLabel(entry.request.method),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _shortUrl(entry.request.url),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$time   ·   ${entry.status ?? 'Failed'}',
                  style: VexTheme.text(size: 11, color: VexTheme.subtle),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _collectionList() {
    final collections = model.filteredCollections;
    if (collections.isEmpty) {
      return RailNote(
        model.isFiltering
            ? 'No matching collections'
            : 'Save a request to start a collection',
      );
    }

    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      itemCount: collections.length,
      itemBuilder: (context, index) =>
          _collectionBranch(collections[index], 0, false),
    );
  }

  Widget _collectionBranch(
    RequestCollection collection,
    int depth,
    bool ancestorMatches,
  ) {
    final isOpen = model.isExpanded(collection.id);
    final includeAll =
        ancestorMatches || model.matchesCollectionName(collection);
    final requests = model.matchingRequests(collection, includeAll: includeAll);
    final indent = depth.clamp(0, 5) * 12.0;
    final isFolder = depth > 0;
    final active = model.activeTab;
    void toggle() => model.toggleCollection(collection.id);
    void createFolder() => onNewFolder(collection);
    void delete() => onDeleteCollection(collection, isFolder);

    return Column(
      key: ValueKey(collection.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(left: indent),
          child: VexContextMenu(
            items: [
              VexMenuItem(
                label: isFolder ? 'Folder details' : 'Collection details',
                glyph: LucideIcons300.settings,
                value: () => model.openCollectionDetails(collection.id),
              ),
              VexMenuItem(
                label: 'New folder',
                glyph: LucideIcons300.folderPlus,
                value: createFolder,
              ),
              if (!model.isFiltering)
                VexMenuItem(
                  label: isOpen ? 'Collapse' : 'Expand',
                  glyph: isOpen
                      ? LucideIcons300.chevronUp
                      : LucideIcons300.chevronDown,
                  value: toggle,
                ),
              VexMenuItem(
                label: isFolder ? 'Delete folder' : 'Delete collection',
                glyph: LucideIcons300.trash2,
                value: delete,
              ),
            ],
            child: VexButton(
              label: '${isOpen ? 'Collapse' : 'Expand'} ${collection.name}',
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onPress: toggle,
              selected:
                  active is CollectionTab &&
                  active.collection.id == collection.id,
              child: Row(
                children: [
                  Icon(
                    isOpen
                        ? LucideIcons300.chevronDown
                        : LucideIcons300.chevronRight,
                    color: VexTheme.subtle,
                    size: VexTheme.iconSize,
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    LucideIcons300.folder,
                    color: VexTheme.subtle,
                    size: VexTheme.iconSize,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(collection.name)),
                ],
              ),
            ),
          ),
        ),
        if (isOpen)
          for (final folder in collection.folders)
            if (includeAll || model.matchesCollection(folder))
              _collectionBranch(folder, depth + 1, includeAll),
        if (isOpen)
          for (final item in requests)
            Padding(
              key: ValueKey(item.id),
              padding: EdgeInsets.only(left: indent + 20),
              child: VexContextMenu(
                items: [
                  VexMenuItem(
                    label: 'Open request',
                    value: () => model.openSaved(item),
                  ),
                  VexMenuItem(
                    label: 'Delete request',
                    glyph: LucideIcons300.trash2,
                    value: () => onDeleteSaved(collection, item),
                  ),
                ],
                child: VexButton(
                  label: 'Open ${item.name}',
                  selected: active is RequestTab && active.savedId == item.id,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  onPress: () => model.openSaved(item),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: MethodLabel(item.request.method),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item.name)),
                    ],
                  ),
                ),
              ),
            ),
        if (isOpen && collection.requests.isEmpty && collection.folders.isEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(indent + 24, 4, 8, 8),
            child: Text(
              depth == 0 ? 'No saved requests' : 'Empty folder',
              style: const TextStyle(color: VexTheme.subtle, fontSize: 11),
            ),
          ),
      ],
    );
  }

  String _shortUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri == null || uri.host.isEmpty ? value : '${uri.host}${uri.path}';
  }
}
