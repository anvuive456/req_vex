import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../domain/response_data.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';

class ResponseBody extends StatelessWidget {
  const ResponseBody({super.key, required this.response});

  final ResponseData response;

  @override
  Widget build(BuildContext context) {
    if (response.body.isEmpty) {
      return const EmptyPanel(
        title: 'Empty response body',
        detail: 'The server returned no body',
      );
    }

    final lines = const LineSplitter().convert(response.body);
    final style = VexTheme.text(size: 12, code: true, color: VexTheme.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            response.truncated
                ? 'Preview limited to 1 MiB'
                : response.isJson
                ? 'JSON'
                : 'Text',
            style: VexTheme.text(
              size: 11,
              weight: FontWeight.w600,
              color: response.truncated ? VexTheme.warning : VexTheme.subtle,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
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
          ),
        ),
      ],
    );
  }
}
