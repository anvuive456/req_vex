import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'field_editor.dart';
import 'field_table.dart';
import 'panel_heading.dart';
import 'request_tab.dart';
import 'section_tabs.dart';

class RequestPanel extends StatelessWidget {
  const RequestPanel({
    super.key,
    required this.tab,
    required this.onSelect,
    required this.onEdited,
  });

  final RequestTab tab;
  final ValueChanged<int> onSelect;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: VexTheme.paper,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelHeading(title: 'Request'),
        SectionTabs(
          labels: const ['Params', 'Headers', 'Body'],
          selected: tab.requestSection,
          onSelect: onSelect,
        ),
        Expanded(
          child: switch (tab.requestSection) {
            0 => _keyValues(
              tab.params,
              'parameter',
              'Query parameters go in the URL',
            ),
            1 => _keyValues(
              tab.headers,
              'header',
              'Headers to send with the request',
            ),
            _ => Padding(
              padding: const EdgeInsets.all(12),
              child: VexInput(
                controller: tab.body,
                label: 'Raw request body',
                hint: 'Raw request body',
                code: true,
                multiline: true,
                onChanged: onEdited,
              ),
            ),
          },
        ),
      ],
    ),
  );
  Widget _keyValues(List<FieldEditor> fields, String type, String help) =>
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    help,
                    style: VexTheme.text(size: 12, color: VexTheme.subtle),
                  ),
                ),
                VexButton(
                  label: 'Add $type',
                  glyph: LucideIcons300.plus,
                  outline: true,
                  onPress: () {
                    fields.add(FieldEditor());
                    onEdited();
                  },
                  child: const Text('Add row'),
                ),
              ],
            ),
          ),
          Expanded(
            child: FieldTable(
              nameHeading: 'Key',
              hasActions: true,
              rowCount: fields.length,
              findRowIndex: (key) {
                final index = fields.indexOf(
                  (key as ObjectKey).value as FieldEditor,
                );
                return index == -1 ? null : index;
              },
              empty: EmptyPanel(
                title: type == 'header' ? 'No headers' : 'No query parameters',
                detail: type == 'header'
                    ? 'Add a header when your API requires one'
                    : 'Add a key and value to send a parameter',
              ),
              rowBuilder: (context, index) {
                final field = fields[index];
                return FieldTableRow(
                  key: ObjectKey(field),
                  name: VexInput(
                    controller: field.name,
                    label: '$type ${index + 1} key',
                    hint: 'Key',
                    code: true,
                    tableCell: true,
                    onChanged: onEdited,
                  ),
                  value: VexInput(
                    controller: field.value,
                    label: '$type ${index + 1} value',
                    hint: 'Value',
                    code: true,
                    tableCell: true,
                    onChanged: onEdited,
                  ),
                  action: VexButton(
                    label: 'Remove $type ${index + 1}',
                    glyph: LucideIcons300.x,
                    onPress: () {
                      fields.remove(field);
                      onEdited();
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => field.dispose(),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
}
