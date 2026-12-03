import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/request_collection.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../controls/vex_context_menu.dart';
import '../controls/vex_menu.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'rail_note.dart';
import 'request_tab.dart';
import 'sidebar_list.dart';
import 'workspace_tab.dart';
import 'workspace_view_model.dart';

/// Collections, their folders and saved requests as an expandable tree.
class CollectionTree extends StatelessWidget {
  const CollectionTree({
    required this.model,
    required this.onNewFolder,
    required this.onDeleteCollection,
    required this.onDeleteSaved,
    super.key,
  });

  static const rowHeight = 32.0;
  static const indentStep = 12.0;

  final WorkspaceViewModel model;
  final ValueChanged<RequestCollection> onNewFolder;
  final void Function(RequestCollection collection, bool isFolder)
  onDeleteCollection;
  final void Function(RequestCollection collection, SavedRequest request)
  onDeleteSaved;

  @override
  Widget build(BuildContext context) {
    final collections = model.filteredCollections;
    if (collections.isEmpty) {
      return RailNote(
        model.filter.isFiltering
            ? 'No matching collections'
            : 'Save a request to start a collection',
      );
    }
    return SidebarList(
      key: const ValueKey('collections'),
      rows: [
        for (final collection in collections)
          ..._rows(collection, depth: 0, ancestorMatches: false),
      ],
    );
  }

  /// Flattens [collection] and its open descendants into list rows.
  Iterable<SidebarRow> _rows(
    RequestCollection collection, {
    required int depth,
    required bool ancestorMatches,
  }) sync* {
    final filter = model.filter;
    final isOpen = filter.isExpanded(collection.id);
    final indent = depth * indentStep;
    yield (
      label: collection.name,
      leading: indent + 18 + VexTheme.iconSize,
      height: rowHeight,
      build: () => _withIndentGuides(
        depth,
        _collectionRow(collection, depth, indent, isOpen),
        key: ValueKey(collection.id),
      ),
    );
    if (!isOpen) return;

    // Once a collection's name matches, show everything inside it.
    final includeAll =
        ancestorMatches || filter.matchesCollectionName(collection);
    for (final folder in collection.folders) {
      if (includeAll || filter.matchesCollection(folder)) {
        yield* _rows(folder, depth: depth + 1, ancestorMatches: includeAll);
      }
    }
    for (final item in filter.matchingRequests(
      collection,
      includeAll: includeAll,
    )) {
      yield (
        label: item.name,
        leading: indent + MethodLabel.columnWidth + 38,
        height: rowHeight,
        build: () => _withIndentGuides(
          depth + 1,
          _requestRow(collection, item, indent + 20),
          key: ValueKey(item.id),
        ),
      );
    }
    if (collection.requests.isEmpty && collection.folders.isEmpty) {
      final label = depth == 0 ? 'No saved requests' : 'Empty folder';
      yield (
        label: label,
        leading: indent + 32,
        height: 26,
        build: () => _withIndentGuides(
          depth + 1,
          Padding(
            padding: EdgeInsets.fromLTRB(indent + 24, 4, 8, 8),
            child: Text(
              label,
              style: const TextStyle(color: VexTheme.subtle, fontSize: 11),
            ),
          ),
        ),
      );
    }
  }

  Widget _withIndentGuides(int depth, Widget child, {Key? key}) {
    if (depth == 0) return KeyedSubtree(key: key, child: child);
    return Stack(
      key: key,
      fit: StackFit.expand,
      children: [
        child,
        for (var level = 0; level < depth; level++)
          Positioned(
            left: level * indentStep + indentStep / 2,
            top: 0,
            bottom: 0,
            width: 1,
            child: const ColoredBox(color: VexTheme.line),
          ),
      ],
    );
  }

  Widget _collectionRow(
    RequestCollection collection,
    int depth,
    double indent,
    bool isOpen,
  ) {
    final isFolder = depth > 0;
    final active = model.activeTab;
    void toggle() => model.toggleCollection(collection.id);

    return Padding(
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
            value: () => onNewFolder(collection),
          ),
          if (!model.filter.isFiltering)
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
            value: () => onDeleteCollection(collection, isFolder),
          ),
        ],
        child: VexButton(
          label: '${isOpen ? 'Collapse' : 'Expand'} ${collection.name}',
          padding: const EdgeInsets.symmetric(horizontal: 4),
          onPress: toggle,
          selected:
              active is CollectionTab && active.collection.id == collection.id,
          child: Row(
            children: [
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
    );
  }

  Widget _requestRow(
    RequestCollection collection,
    SavedRequest item,
    double indent,
  ) {
    final active = model.activeTab;
    return Padding(
      padding: EdgeInsets.only(left: indent),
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
                width: MethodLabel.columnWidth,
                child: MethodLabel(item.request.method),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(item.name)),
            ],
          ),
        ),
      ),
    );
  }
}
