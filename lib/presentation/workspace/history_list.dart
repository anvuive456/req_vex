import 'package:flutter/widgets.dart';

import '../../domain/history_entry.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'rail_note.dart';
import 'sidebar_list.dart';

/// Sent requests, newest first, as shown in the History sidebar.
class HistoryList extends StatelessWidget {
  const HistoryList({
    required this.entries,
    required this.filtering,
    required this.onOpen,
    super.key,
  });

  static const rowHeight = 48.0;

  final List<HistoryEntry> entries;

  /// Whether [entries] is narrowed by the sidebar filter.
  final bool filtering;
  final ValueChanged<HistoryEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return RailNote(
        filtering ? 'No matching requests' : 'Sent requests appear here',
      );
    }
    return SidebarList(
      key: const ValueKey('history'),
      rows: [
        for (final entry in entries)
          (
            label: _shortUrl(entry.request.url),
            leading: MethodLabel.columnWidth + 18,
            height: rowHeight,
            build: () => _row(entry),
          ),
      ],
    );
  }

  Widget _row(HistoryEntry entry) {
    final status = entry.status;
    return VexButton(
      height: rowHeight,
      label:
          '${entry.request.method} ${entry.request.url}, ${status ?? 'failed'}',
      padding: const EdgeInsets.symmetric(horizontal: 4),
      onPress: () => onOpen(entry),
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
            '${_time(entry.at.toLocal())}   ·   ${status ?? 'Failed'}',
            style: VexTheme.text(size: 11, color: VexTheme.subtle),
          ),
        ],
      ),
    );
  }

  /// `MM/DD  HH:MM`
  static String _time(DateTime at) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(at.month)}/${two(at.day)}  ${two(at.hour)}:${two(at.minute)}';
  }

  static String _shortUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri == null || uri.host.isEmpty ? value : '${uri.host}${uri.path}';
  }
}
