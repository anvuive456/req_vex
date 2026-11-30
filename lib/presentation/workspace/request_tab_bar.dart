import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'request_tab.dart';
import 'status_dot.dart';

class RequestTabBar extends StatelessWidget {
  const RequestTabBar({
    super.key,
    required this.tabs,
    required this.active,
    required this.onSelect,
    required this.onClose,
    required this.onNewRequest,
  });

  final List<RequestTab> tabs;
  final RequestTab? active;
  final ValueChanged<int> onSelect;
  final ValueChanged<RequestTab> onClose;
  final VoidCallback onNewRequest;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    decoration: const BoxDecoration(
      color: VexTheme.rail,
      border: Border(bottom: BorderSide(color: VexTheme.line)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Flexible(
          child: ListView.separated(
            primary: false,
            scrollDirection: Axis.horizontal,
            shrinkWrap: true,
            itemCount: tabs.length,
            separatorBuilder: (context, index) => const SizedBox(width: 4),
            itemBuilder: (context, index) {
              final tab = tabs[index];
              final selected = active == tab;
              return Center(
                key: ObjectKey(tab),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected ? VexTheme.paper : null,
                    border: Border.all(
                      color: selected ? VexTheme.line : const Color(0x00000000),
                    ),
                    borderRadius: BorderRadius.circular(
                      VexTheme.controlRadius + 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VexButton(
                        label:
                            '${tab.method} ${tab.title}${tab.dirty ? ', unsaved changes' : ''}',
                        selected: selected,
                        fillSelection: false,
                        onPress: () => onSelect(index),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MethodLabel(tab.method),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 122),
                              child: Text(tab.title),
                            ),
                            if (tab.dirty) ...[
                              const SizedBox(width: 8),
                              const StatusDot(VexTheme.warning),
                            ],
                          ],
                        ),
                      ),
                      VexButton(
                        label: 'Close ${tab.title}',
                        glyph: LucideIcons300.x,
                        onPress: () => onClose(tab),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 4),
        VexButton(
          label: 'New tab',
          glyph: LucideIcons300.plus,
          onPress: onNewRequest,
        ),
      ],
    ),
  );
}
