import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../../domain/response_data.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'field_table.dart';
import 'panel_heading.dart';
import 'request_tab.dart';
import 'response_body.dart';
import 'response_body_format.dart';
import 'section_tabs.dart';
import 'status_dot.dart';

class ResponsePanel extends StatelessWidget {
  const ResponsePanel({
    super.key,
    required this.tab,
    required this.onSelect,
    required this.onFormatSelected,
    required this.onCopy,
  });

  final RequestTab tab;
  final ValueChanged<int> onSelect;
  final ValueChanged<ResponseBodyFormat> onFormatSelected;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final response = tab.response;
    final busy = tab.operation != null;
    final error = tab.error;
    final statusColor = switch (response?.status ?? 0) {
      _ when error != null => VexTheme.error,
      >= 400 => VexTheme.error,
      >= 300 => VexTheme.warning,
      >= 200 => VexTheme.success,
      _ when busy => VexTheme.accent,
      _ => VexTheme.subtle,
    };
    final status = switch (response) {
      final result? => '${result.status} ${result.reason}'.trim(),
      null when busy => 'Sending…',
      null when error == 'Request canceled.' => 'Canceled',
      null when error != null => 'Request failed',
      null => null,
    };
    return ColoredBox(
      color: VexTheme.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelHeading(
            title: 'Response',
            trailing: VexButton(
              label: tab.copied ? 'Copied' : 'Copy response',
              glyph: tab.copied ? LucideIcons300.check : LucideIcons300.copy,
              onPress: response == null ? null : onCopy,
            ),
          ),
          SectionTabs(
            labels: const ['Body', 'Headers'],
            selected: tab.responseSection,
            onSelect: onSelect,
          ),

          Expanded(
            child: error != null
                ? EmptyPanel(
                    title: error == 'Request canceled.'
                        ? 'Request canceled'
                        : 'Could not send request',
                    detail: error == 'Request canceled.'
                        ? 'Select Send to try again'
                        : error,
                  )
                : busy
                ? const EmptyPanel(
                    title: 'Waiting for response',
                    detail: 'Select Cancel to stop the request',
                  )
                : response == null
                ? const EmptyPanel(
                    title: 'No response yet',
                    detail: 'Select Send to inspect the response',
                  )
                : tab.responseSection == 1
                ? _responseHeaders(response)
                : ResponseBody(
                    response: response,
                    format: tab.bodyFormat,
                    onFormatSelected: onFormatSelected,
                  ),
          ),

          if (status != null)
            Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: VexTheme.rail,
                border: Border(bottom: BorderSide(color: VexTheme.line)),
              ),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    StatusDot(statusColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        status,
                        overflow: TextOverflow.ellipsis,
                        style: VexTheme.text(
                          size: 12,
                          color: statusColor,
                          weight: FontWeight.w600,
                          code: response != null,
                        ),
                      ),
                    ),
                    if (response != null) ...[
                      const SizedBox(width: 12),
                      Text(
                        '${response.elapsed.inMilliseconds} ms',
                        style: VexTheme.text(
                          size: 12,
                          code: true,
                          color: VexTheme.subtle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _formatSize(response.bytes),
                        style: VexTheme.text(
                          size: 12,
                          code: true,
                          color: VexTheme.subtle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _responseHeaders(ResponseData response) {
    Widget cell(String text, {FontWeight weight = FontWeight.w400}) => Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        text,
        style: VexTheme.text(code: true, size: 12, weight: weight),
      ),
    );

    return FieldTable(
      nameHeading: 'Header',
      rowCount: response.headers.length,
      empty: const EmptyPanel(
        title: 'No response headers',
        detail: 'The server returned no headers',
      ),
      rowBuilder: (context, index) {
        final header = response.headers[index];
        return FieldTableRow(
          name: cell(header.name, weight: FontWeight.w600),
          value: cell(header.value),
        );
      },
    );
  }

  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KiB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
}
