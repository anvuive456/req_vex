import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';

class WorkspaceFooter extends StatelessWidget {
  const WorkspaceFooter({
    super.key,
    required this.requestVisible,
    required this.responseVisible,
    required this.onToggleRequest,
    required this.onToggleResponse,
  });

  final bool requestVisible;
  final bool responseVisible;
  final VoidCallback? onToggleRequest;
  final VoidCallback? onToggleResponse;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: const BoxDecoration(
      color: VexTheme.canvas,
      border: Border(top: BorderSide(color: VexTheme.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Local workspace',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VexTheme.text(size: 12, color: VexTheme.subtle),
          ),
        ),
        VexButton(
          label: requestVisible ? 'Hide Request pane' : 'Show Request pane',
          glyph: requestVisible
              ? LucideIcons300.panelLeftClose
              : LucideIcons300.panelLeftOpen,
          selected: requestVisible && onToggleRequest != null,
          onPress: onToggleRequest,
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 3),
        ),
        const SizedBox(width: 4),
        VexButton(
          label: responseVisible ? 'Hide Response pane' : 'Show Response pane',
          glyph: responseVisible
              ? LucideIcons300.panelRightClose
              : LucideIcons300.panelRightOpen,
          selected: responseVisible && onToggleResponse != null,
          onPress: onToggleResponse,
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 3),
        ),
      ],
    ),
  );
}
