import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../domain/history_entry.dart';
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
    return _SidebarList(
      key: const ValueKey('history'),
      rows: [
        for (final entry in entries)
          (
            label: _shortUrl(entry.request.url),
            leading: MethodLabel.columnWidth + 18,
            height: 48,
            build: () => _historyRow(entry),
          ),
      ],
    );
  }

  Widget _historyRow(HistoryEntry entry) {
    final at = entry.at.toLocal();
    final time =
        '${at.month.toString().padLeft(2, '0')}/${at.day.toString().padLeft(2, '0')}  ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return VexButton(
      height: 48,
      label:
          '${entry.request.method} ${entry.request.url}, ${entry.status ?? 'failed'}',
      padding: const EdgeInsets.symmetric(horizontal: 4),
      onPress: () => model.openHistory(entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              SizedBox(
                width: MethodLabel.columnWidth,
                child: MethodLabel(entry.request.method),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(_shortUrl(entry.request.url))),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$time   ·   ${entry.status ?? 'Failed'}',
            style: VexTheme.text(size: 11, color: VexTheme.subtle),
          ),
        ],
      ),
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

    return _SidebarList(
      key: const ValueKey('collections'),
      rows: [
        for (final collection in collections)
          ..._collectionRows(collection, 0, false),
      ],
    );
  }

  Iterable<_SidebarRow> _collectionRows(
    RequestCollection collection,
    int depth,
    bool ancestorMatches,
  ) sync* {
    final isOpen = model.isExpanded(collection.id);
    final indent = depth * 12.0;
    yield (
      label: collection.name,
      leading: indent + 22 + 2 * VexTheme.iconSize,
      height: 32,
      build: () => _collectionRow(collection, depth, indent, isOpen),
    );
    if (!isOpen) return;

    final includeAll =
        ancestorMatches || model.matchesCollectionName(collection);
    for (final folder in collection.folders) {
      if (includeAll || model.matchesCollection(folder)) {
        yield* _collectionRows(folder, depth + 1, includeAll);
      }
    }
    for (final item in model.matchingRequests(
      collection,
      includeAll: includeAll,
    )) {
      yield (
        label: item.name,
        leading: indent + MethodLabel.columnWidth + 38,
        height: 32,
        build: () => _requestRow(collection, item, indent + 20),
      );
    }
    if (collection.requests.isEmpty && collection.folders.isEmpty) {
      final label = depth == 0 ? 'No saved requests' : 'Empty folder';
      yield (
        label: label,
        leading: indent + 32,
        height: 26,
        build: () => Padding(
          padding: EdgeInsets.fromLTRB(indent + 24, 4, 8, 8),
          child: Text(
            label,
            style: const TextStyle(color: VexTheme.subtle, fontSize: 11),
          ),
        ),
      );
    }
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
    void createFolder() => onNewFolder(collection);
    void delete() => onDeleteCollection(collection, isFolder);

    return Padding(
      key: ValueKey(collection.id),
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
              active is CollectionTab && active.collection.id == collection.id,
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
    );
  }

  Widget _requestRow(
    RequestCollection collection,
    SavedRequest item,
    double indent,
  ) {
    final active = model.activeTab;
    return Padding(
      key: ValueKey(item.id),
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

  String _shortUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri == null || uri.host.isEmpty ? value : '${uri.host}${uri.path}';
  }
}

typedef _SidebarRow = ({
  String label,
  double leading,
  double height,
  Widget Function() build,
});

class _SidebarList extends StatefulWidget {
  const _SidebarList({required this.rows, super.key});

  final List<_SidebarRow> rows;

  @override
  State<_SidebarList> createState() => _SidebarListState();
}

class _SidebarListState extends State<_SidebarList> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  double _contentWidth(BuildContext context) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final style = VexTheme.text(size: 12, weight: FontWeight.w500);
    var width = 0.0;
    for (final row in widget.rows) {
      painter.text = TextSpan(text: row.label, style: style);
      painter.layout();
      final rowWidth = row.leading + painter.width.ceilToDouble();
      if (rowWidth > width) width = rowWidth;
    }
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final width = _contentWidth(context);
    return RawScrollbar(
      controller: _vertical,
      thumbColor: VexTheme.subtle,
      notificationPredicate: (notification) =>
          notification.metrics.axis == Axis.vertical,
      child: RawScrollbar(
        controller: _horizontal,
        thumbColor: VexTheme.subtle,
        notificationPredicate: (notification) =>
            notification.metrics.axis == Axis.horizontal,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: TableView.builder(
            primary: false,
            horizontalDetails: ScrollableDetails.horizontal(
              controller: _horizontal,
            ),
            verticalDetails: ScrollableDetails.vertical(controller: _vertical),
            diagonalDragBehavior: DiagonalDragBehavior.free,
            columnCount: 1,
            rowCount: widget.rows.length,
            columnBuilder: (_) => TableSpan(
              extent: MaxTableSpanExtent(
                FixedTableSpanExtent(width),
                const RemainingTableSpanExtent(),
              ),
            ),
            rowBuilder: (index) => TableSpan(
              extent: FixedTableSpanExtent(widget.rows[index].height),
              padding: TableSpanPadding(
                trailing: index == widget.rows.length - 1 ? 12 : 0,
              ),
            ),
            cellBuilder: (_, vicinity) =>
                TableViewCell(child: widget.rows[vicinity.row].build()),
          ),
        ),
      ),
    );
  }
}
