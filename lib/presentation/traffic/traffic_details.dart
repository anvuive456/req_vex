import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/traffic/captured_request.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'app_icon.dart';
import 'traffic_table.dart';

/// Request and response previews for the selected captured request.
class TrafficDetails extends StatelessWidget {
  const TrafficDetails({
    required this.request,
    required this.icon,
    required this.onClose,
    super.key,
  });

  final CapturedRequest request;
  final Uint8List? icon;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sections = {
      'Request': '${request.method} ${request.url}',
      'Protocol': request.protocol,
      'Status': request.statusCode?.toString() ?? '',
      if (request.error.isNotEmpty) 'Error': request.error,
      'Request headers': request.requestHeaders,
      'Request body': request.requestBody,
      'Response headers': request.responseHeaders,
      'Response body': request.responseBody,
    };
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: VexTheme.paper,
        border: Border(left: BorderSide(color: VexTheme.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            // Lines up with the table's pinned heading row.
            height: TrafficTable.headingHeight,
            padding: const EdgeInsets.only(left: 12, right: 4),
            decoration: const BoxDecoration(
              color: VexTheme.rail,
              border: Border(bottom: BorderSide(color: VexTheme.line)),
            ),
            child: Row(
              children: [
                AppIcon(icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    request.app,
                    overflow: TextOverflow.ellipsis,
                    style: VexTheme.text(size: 12, weight: FontWeight.w500),
                  ),
                ),
                VexButton(
                  label: 'Close request details',
                  glyph: LucideIcons300.x,
                  height: 28,
                  onPress: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: SelectableRegion(
              selectionControls: emptyTextSelectionControls,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  for (final MapEntry(key: title, value: value)
                      in sections.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: VexTheme.text(
                                size: 12,
                                weight: FontWeight.w500,
                                color: VexTheme.subtle,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            value.isEmpty ? '—' : value,
                            style: VexTheme.text(size: 12, code: true),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
