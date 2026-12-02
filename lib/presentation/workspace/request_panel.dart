import 'package:file_selector/file_selector.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../../domain/request_data.dart';
import '../controls/choose_menu.dart';
import '../controls/code_text_field.dart';
import '../controls/json_body_formatter.dart';
import '../controls/syntax_editor.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'field_editor.dart';
import 'field_table.dart';
import 'request_body_file_cell.dart';
import 'request_tab.dart';
import 'section_tabs.dart';

class RequestPanel extends StatelessWidget {
  const RequestPanel({
    super.key,
    required this.tab,
    required this.variables,
    this.environmentVariables = const {},
    required this.onSelect,
    required this.onEdited,
    required this.onRemoveField,
    this.pickBodyFile = openFile,
  });

  final RequestTab tab;
  final Map<String, String> variables;
  final Set<String> environmentVariables;
  final ValueChanged<int> onSelect;
  final VoidCallback onEdited;
  final void Function(List<FieldEditor> fields, FieldEditor field)
  onRemoveField;
  final Future<XFile?> Function() pickBodyFile;

  static const _fieldTypeLabels = {
    RequestBodyFieldType.text: 'Text',
    RequestBodyFieldType.file: 'File',
  };

  static const _bodyModeLabels = {
    RequestBodyMode.raw: 'Raw',
    RequestBodyMode.json: 'JSON',
    RequestBodyMode.formData: 'Form Data',
    RequestBodyMode.urlEncoded: 'URL Encoded',
  };

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: VexTheme.paper,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTabs(
          labels: const ['Params', 'Headers', 'Body', 'Script'],
          selected: tab.requestSection,
          onSelect: onSelect,
        ),
        Expanded(
          child: switch (tab.requestSection) {
            0 => _keyValues(
              tab.params,
              'parameter',
              'Query parameters go in the URL',
              emptyTitle: 'No query parameters',
              emptyDetail: 'Add a key and value to send a parameter',
            ),
            1 => _keyValues(
              tab.headers,
              'header',
              'Headers to send with the request',
              emptyTitle: 'No headers',
              emptyDetail: 'Add a header when your API requires one',
            ),
            3 => _script(),
            _ => _body(),
          },
        ),
      ],
    ),
  );

  Widget _script() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        flex: 3,
        child: SyntaxEditor(
          key: ObjectKey(tab.script),
          controller: tab.script,
          language: CodeLanguage.javascript,
          environmentVariables: environmentVariables,
          label: 'JavaScript request script',
          hint: 'Write a JavaScript request script',
          lineNumbers: true,
          onChanged: onEdited,
        ),
      ),
      if (tab.scriptOutput.isNotEmpty)
        Flexible(
          child: Container(
            decoration: const BoxDecoration(
              color: VexTheme.canvas,
              border: Border(top: BorderSide(color: VexTheme.line)),
            ),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              shrinkWrap: true,
              children: [
                Text(
                  'Script output',
                  style: VexTheme.text(weight: FontWeight.w600),
                ),
                Text(
                  tab.scriptOutput.join('\n'),
                  style: VexTheme.text(code: true, size: 12),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _body() {
    const dropdownSpace = 48.0;
    final mode = tab.requestBodyMode;
    final label = _bodyModeLabels[mode]!;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (mode.usesFields)
          Padding(
            padding: const EdgeInsets.only(bottom: dropdownSpace),
            child: _keyValues(
              tab.bodyFields,
              'body field',
              'Form fields to send in the body',
              bodyMode: mode,
              emptyTitle: 'No body fields',
              emptyDetail: 'Add a key and value to send a form field',
            ),
          )
        else if (mode == RequestBodyMode.json)
          SyntaxEditor(
            key: ObjectKey(tab.body),
            controller: tab.body,
            language: CodeLanguage.json,
            environmentVariables: environmentVariables,
            lineNumbers: true,
            variables: variables,
            label: '$label request body',
            hint: '$label request body',
            bottomInset: dropdownSpace,
            onChanged: onEdited,
          )
        else
          CodeTextField(
            controller: tab.body,
            lineNumbers: true,
            variables: variables,
            label: '$label request body',
            hint: '$label request body',
            bottomInset: dropdownSpace,
            onChanged: onEdited,
          ),
        if (mode == RequestBodyMode.json)
          Positioned(
            right: 12,
            bottom: 8,
            child: VexButton(
              label: 'Format JSON',
              outline: true,
              backgroundColor: VexTheme.paper,
              onPress: () {
                final formatted = JsonBodyFormatter.format(tab.body.text);
                if (formatted == null || formatted == tab.body.text) return;
                tab.body.value = TextEditingValue(
                  text: formatted,
                  selection: TextSelection.collapsed(offset: formatted.length),
                );
                onEdited();
              },
            ),
          ),
        Positioned(
          left: 12,
          bottom: 8,
          child: Builder(
            builder: (context) => VexButton(
              label: 'Request body type, $label',
              outline: true,
              backgroundColor: VexTheme.paper,
              onPress: () async {
                final selected = await chooseMenu(
                  context,
                  _bodyModeLabels.values.toList(),
                  label,
                );
                if (!context.mounted || selected == null || selected == label) {
                  return;
                }
                tab.requestBodyMode = _bodyModeLabels.entries
                    .firstWhere((entry) => entry.value == selected)
                    .key;
                onEdited();
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [Text(label), const Icon(LucideIcons300.chevronDown)],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bodyFieldType(RequestBodyFieldEditor field, int row) => Builder(
    builder: (context) {
      final label = _fieldTypeLabels[field.type]!;
      return VexButton(
        label: 'Body field $row type, $label',
        height: 30,
        centerLabel: false,
        padding: const EdgeInsets.symmetric(
          horizontal: VexTheme.tableCellHorizontalPadding,
        ),
        onPress: () async {
          final selected = await chooseMenu(
            context,
            _fieldTypeLabels.values.toList(),
            label,
          );
          if (!context.mounted || selected == null || selected == label) return;
          field.type = _fieldTypeLabels.entries
              .firstWhere((entry) => entry.value == selected)
              .key;
          onEdited();
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            const Icon(LucideIcons300.chevronDown, size: 12),
          ],
        ),
      );
    },
  );

  Widget _keyValues(
    List<FieldEditor> fields,
    String type,
    String help, {
    required String emptyTitle,
    required String emptyDetail,
    RequestBodyMode? bodyMode,
  }) {
    final multipart = bodyMode == RequestBodyMode.formData;
    final rows = bodyMode == RequestBodyMode.urlEncoded
        ? tab.bodyFields
              .where((field) => field.type == RequestBodyFieldType.text)
              .toList()
        : fields;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  help,
                  style: VexTheme.text(size: 12, color: VexTheme.subtle),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: FieldTable(
            nameHeading: 'Key',
            typeHeading: multipart ? 'Type' : null,
            hasActions: true,
            hasCheckbox: true,
            rowCount: rows.length,
            findRowIndex: (key) {
              final index = rows.indexOf(
                (key as ObjectKey).value as FieldEditor,
              );
              return index == -1 ? null : index;
            },
            empty: EmptyPanel(title: emptyTitle, detail: emptyDetail),
            rowBuilder: (context, index) {
              final field = rows[index];
              final row = index + 1;
              final bodyField = multipart
                  ? field as RequestBodyFieldEditor
                  : null;
              return FieldTableRow(
                key: ObjectKey(field),
                leading: Semantics(
                  checked: field.enabled,
                  child: VexButton(
                    label: 'Enable $type $row',
                    glyph: field.enabled
                        ? LucideIcons300.squareCheck
                        : LucideIcons300.square,
                    padding: EdgeInsets.zero,
                    height: 30,
                    onPress: () {
                      field.enabled = !field.enabled;
                      onEdited();
                    },
                  ),
                ),
                name: VexInput(
                  controller: field.name,
                  variables: variables,
                  label: '$type ${index + 1} key',
                  hint: 'Key',
                  code: true,
                  tableCell: true,
                  height: 30,
                  onChanged: onEdited,
                ),
                type: bodyField == null ? null : _bodyFieldType(bodyField, row),
                value:
                    bodyField != null &&
                        bodyField.type == RequestBodyFieldType.file
                    ? RequestBodyFileCell(
                        row: row,
                        path: bodyField.filePath,
                        pickFile: pickBodyFile,
                        onSelected: (path) {
                          bodyField.filePath = path;
                          onEdited();
                        },
                      )
                    : VexInput(
                        controller: field.value,
                        variables: variables,
                        label: '$type ${index + 1} value',
                        hint: 'Value',
                        code: true,
                        tableCell: true,
                        height: 30,
                        onChanged: onEdited,
                      ),
                action: VexButton(
                  label: 'Remove $type ${index + 1}',
                  glyph: LucideIcons300.x,
                  height: 30,
                  onPress: identical(field, fields.last) && !field.hasContent
                      ? null
                      : () => onRemoveField(fields, field),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
