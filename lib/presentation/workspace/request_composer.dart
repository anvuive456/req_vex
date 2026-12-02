import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../../application/curl_request.dart';

import '../../domain/request_data.dart';
import '../controls/choose_menu.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'request_tab.dart';

class RequestComposer extends StatelessWidget {
  const RequestComposer({
    super.key,
    required this.tab,
    required this.variables,
    required this.onMethodChanged,
    required this.onEdited,
    required this.onSend,
    required this.onCurlError,
    required this.onCancel,
    required this.onSave,
  });

  final RequestTab tab;
  final Map<String, String> variables;
  final ValueChanged<String> onMethodChanged;
  final VoidCallback onEdited;
  final VoidCallback onSend;
  final ValueChanged<String> onCurlError;
  static final _command = RegExp(r'^\s*curl(?:\.exe)?\s', caseSensitive: false);

  TextEditingValue _applyCommand(String command, TextEditingValue fallback) {
    try {
      final request = CurlRequest.parse(command);
      tab.applyCurl(request);
      onEdited();
      return TextEditingValue(
        text: request.url,
        selection: TextSelection.collapsed(offset: request.url.length),
      );
    } on FormatException catch (error) {
      onCurlError(error.message);
      return fallback;
    }
  }

  TextEditingValue _formatInput(TextEditingValue old, TextEditingValue next) {
    if (!old.selection.isValid || !next.composing.isCollapsed) return next;
    final start = old.selection.start;
    final end = next.text.length - (old.text.length - old.selection.end);
    if (end - start <= 1 || end > next.text.length) return next;
    final inserted = next.text.substring(start, end);
    return _command.hasMatch(inserted) ? _applyCommand(inserted, old) : next;
  }

  void _submit() {
    if (_command.hasMatch(tab.url.text)) {
      tab.url.value = _applyCommand(tab.url.text, tab.url.value);
    } else {
      onSend();
    }
  }

  final VoidCallback onCancel;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final sending = tab.operation != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: VexTheme.canvas,
        border: Border(bottom: BorderSide(color: VexTheme.line)),
      ),
      child: Row(
        children: [
          Builder(
            builder: (buttonContext) => SizedBox(
              width: 88,
              child: VexButton(
                label: 'HTTP method, ${tab.method}',
                outline: true,
                backgroundColor: VexTheme.paper,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPress: () async {
                  final next = await chooseMenu(
                    buttonContext,
                    methods,
                    tab.method,
                    itemBuilder: MethodLabel.new,
                  );
                  if (context.mounted && next != null && next != tab.method) {
                    onMethodChanged(next);
                  }
                },
                child: Row(
                  children: [
                    Expanded(child: MethodLabel(tab.method)),
                    const Icon(
                      LucideIcons300.chevronDown,
                      color: VexTheme.subtle,
                      size: VexTheme.iconSize,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: VexInput(
              controller: tab.url,
              variables: variables,
              label: 'Request URL',
              hint: 'Enter URL or paste cURL',
              commandFormatter: TextInputFormatter.withFunction(_formatInput),
              code: true,
              onChanged: onEdited,
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(width: 8),
          VexButton(
            label: sending ? 'Cancel request' : 'Send request',
            glyph: sending ? LucideIcons300.x : LucideIcons300.send,
            primary: true,
            height: 36,
            onPress: sending ? onCancel : _submit,
            child: Text(sending ? 'Cancel' : 'Send'),
          ),
          const SizedBox(width: 8),
          VexButton(
            label: 'Save request',
            outline: true,
            height: 36,
            onPress: onSave,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
