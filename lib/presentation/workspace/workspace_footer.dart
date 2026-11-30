import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class WorkspaceFooter extends StatelessWidget {
  const WorkspaceFooter({super.key, required this.sendShortcut});

  final String? sendShortcut;

  @override
  Widget build(BuildContext context) {
    final labelStyle = VexTheme.text(size: 12, color: VexTheme.subtle);
    return Container(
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
              style: labelStyle,
            ),
          ),
          if (sendShortcut case final shortcut?)
            Flexible(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Send', style: labelStyle),
                  const SizedBox(width: 8),
                  Flexible(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: VexTheme.paper,
                        border: Border.all(color: VexTheme.line),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          shortcut,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VexTheme.text(
                            size: 11,
                            color: VexTheme.subtle,
                            code: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
