import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/response_data.dart';
import '../controls/choose_menu.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'response_body_format.dart';
import 'response_html_preview.dart';

class ResponseBody extends StatelessWidget {
  const ResponseBody({
    super.key,
    required this.response,
    required this.format,
    required this.onFormatSelected,
  });

  final ResponseData response;
  final ResponseBodyFormat format;
  final ValueChanged<ResponseBodyFormat> onFormatSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: VexTheme.line)),
          ),
          child: Builder(
            builder: (buttonContext) => VexButton(
              label: 'Response body format, ${format.label}',
              outline: true,
              backgroundColor: VexTheme.paper,
              onPress: () async {
                final label = await chooseMenu(buttonContext, [
                  for (final mode in ResponseBodyFormat.values) mode.label,
                ], format.label);
                if (!buttonContext.mounted || label == null) return;
                onFormatSelected(
                  ResponseBodyFormat.values.firstWhere(
                    (mode) => mode.label == label,
                  ),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Text(format.label),
                  const Icon(LucideIcons300.chevronDown),
                ],
              ),
            ),
          ),
        ),
        if (response.truncated)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'Preview limited to 1 MiB',
              style: VexTheme.text(
                size: 11,
                weight: FontWeight.w600,
                color: VexTheme.warning,
              ),
            ),
          ),
        Expanded(
          child: response.rawBody.isEmpty
              ? const EmptyPanel(
                  title: 'Empty response body',
                  detail: 'The server returned no body',
                )
              : switch (format) {
                  ResponseBodyFormat.html => ResponseHtmlPreview(
                    key: ObjectKey(response),
                    html: response.rawBody,
                    sourceUri: response.sourceUri,
                  ),
                  ResponseBodyFormat.json when !response.isJson =>
                    const EmptyPanel(
                      title: 'Could not format as JSON',
                      detail: 'Select Raw to inspect the response source',
                    ),
                  _ => _source(format.text(response)),
                },
        ),
      ],
    );
  }

  Widget _source(String text) {
    final lines = const LineSplitter().convert(text);
    final style = VexTheme.text(size: 12, code: true, color: VexTheme.ink);
    return ListView.builder(
      key: ValueKey(format),
      primary: false,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: lines.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                alignment: Alignment.topRight,
                width: lines.length > 9999 ? 60 : 44,
                padding: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(
                  border: Border(right: BorderSide(color: VexTheme.line)),
                ),
                child: Text(
                  '${index + 1}',
                  style: style.copyWith(color: VexTheme.subtle),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                lines[index].isEmpty ? ' ' : lines[index],
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
