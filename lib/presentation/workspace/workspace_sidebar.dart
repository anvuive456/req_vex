import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../../application/workspace_snapshot.dart';
import '../../domain/history_entry.dart';
import '../../domain/request_collection.dart';
import '../../domain/request_data.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'rail_note.dart';

class WorkspaceSidebar extends StatelessWidget {
  const WorkspaceSidebar({
    super.key,
    required this.snapshot,
    required this.search,
    required this.showHistory,
    required this.expanded,
    required this.selectedRequestId,
    required this.storageError,
    required this.onFilterChanged,
    required this.onNewCollection,
    required this.onClearHistory,
    required this.onRetry,
    required this.onToggleCollection,
    required this.onDeleteCollection,
    required this.onDeleteSaved,
    required this.onOpenSaved,
    required this.onOpenHistory,
  });

  final WorkspaceSnapshot? snapshot;
  final TextEditingController search;
  final bool showHistory;
  final Set<String> expanded;
  final String? selectedRequestId;
  final String? storageError;
  final VoidCallback onFilterChanged;
  final VoidCallback onNewCollection;
  final VoidCallback onClearHistory;
  final VoidCallback onRetry;
  final ValueChanged<String> onToggleCollection;
  final ValueChanged<RequestCollection> onDeleteCollection;
  final void Function(RequestCollection collection, SavedRequest request)
  onDeleteSaved;
  final ValueChanged<SavedRequest> onOpenSaved;
  final ValueChanged<RequestData> onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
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
                if (!showHistory)
                  VexButton(
                    label: 'New collection',
                    glyph: LucideIcons300.plus,
                    onPress: snapshot == null ? null : onNewCollection,
                  )
                else if (snapshot?.history.isNotEmpty == true)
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
              controller: search,
              label: showHistory ? 'Filter history' : 'Filter collections',
              hint: showHistory ? 'Filter history' : 'Filter collections',
              onChanged: onFilterChanged,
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
                                storageError!,
                                style: VexTheme.text(color: VexTheme.error),
                              ),
                              const SizedBox(height: 8),
                              VexButton(
                                label: 'Retry',
                                outline: true,
                                onPress: onRetry,
                              ),
                            ],
                          ),
                        )
                : showHistory
                ? _historyList(snapshot!.history, query)
                : _collectionList(snapshot!.collections, query),
          ),
        ],
      ),
    );
  }

  Widget _historyList(List<HistoryEntry> history, String query) {
    final entries = history
        .where(
          (entry) => '${entry.request.method} ${entry.request.url}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
    if (entries.isEmpty) {
      return RailNote(
        query.isNotEmpty ? 'No matching requests' : 'Sent requests appear here',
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
          onPress: () => onOpenHistory(entry.request),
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

  Widget _collectionList(
    List<RequestCollection> savedCollections,
    String query,
  ) {
    final collections = savedCollections
        .where(
          (collection) =>
              collection.name.toLowerCase().contains(query) ||
              collection.requests.any(
                (item) =>
                    item.name.toLowerCase().contains(query) ||
                    item.request.url.toLowerCase().contains(query),
              ),
        )
        .toList();
    if (collections.isEmpty) {
      return RailNote(
        query.isNotEmpty
            ? 'No matching collections'
            : 'Save a request to start a collection',
      );
    }

    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      itemCount: collections.length,
      itemBuilder: (context, index) {
        final collection = collections[index];
        final isOpen = query.isNotEmpty || expanded.contains(collection.id);
        final requests =
            query.isEmpty || collection.name.toLowerCase().contains(query)
            ? collection.requests
            : collection.requests.where(
                (item) =>
                    item.name.toLowerCase().contains(query) ||
                    item.request.url.toLowerCase().contains(query),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: VexButton(
                    label:
                        '${isOpen ? 'Collapse' : 'Expand'} ${collection.name}',
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    onPress: () => onToggleCollection(collection.id),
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
                VexButton(
                  label: 'Delete ${collection.name}',
                  glyph: LucideIcons300.trash2,
                  onPress: () => onDeleteCollection(collection),
                ),
              ],
            ),
            if (isOpen)
              for (final item in requests)
                Padding(
                  key: ValueKey(item.id),
                  padding: const EdgeInsets.only(left: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: VexButton(
                          label: 'Open ${item.name}',
                          selected: selectedRequestId == item.id,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          onPress: () => onOpenSaved(item),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 48,
                                child: MethodLabel(item.request.method),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(item.name)),
                            ],
                          ),
                        ),
                      ),
                      VexButton(
                        label: 'Delete ${item.name}',
                        glyph: LucideIcons300.trash2,
                        onPress: () => onDeleteSaved(collection, item),
                      ),
                    ],
                  ),
                ),
            if (isOpen && collection.requests.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 4, 8, 8),
                child: Text(
                  'No saved requests',
                  style: TextStyle(color: VexTheme.subtle, fontSize: 11),
                ),
              ),
          ],
        );
      },
    );
  }

  String _shortUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri == null || uri.host.isEmpty ? value : '${uri.host}${uri.path}';
  }
}
