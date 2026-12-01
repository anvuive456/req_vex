import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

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
    required this.onCancel,
    required this.onSave,
  });

  final RequestTab tab;
  final Map<String, String> variables;
  final ValueChanged<String> onMethodChanged;
  final VoidCallback onEdited;
  final VoidCallback onSend;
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
              hint: 'https://api.example.com/resource',
              code: true,
              onChanged: onEdited,
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          VexButton(
            label: sending ? 'Cancel request' : 'Send request',
            glyph: sending ? LucideIcons300.x : LucideIcons300.send,
            primary: true,
            height: 36,
            onPress: sending ? onCancel : onSend,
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
