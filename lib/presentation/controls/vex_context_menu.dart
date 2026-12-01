import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'vex_menu.dart';

class VexContextMenu extends StatelessWidget {
  const VexContextMenu({super.key, required this.items, required this.child});

  final List<VexMenuItem<VoidCallback>> items;
  final Widget child;

  Future<void> _open(BuildContext context, Offset position) async {
    if (items.isEmpty) return;
    final action = await showVexMenu(
      context: context,
      position: position,
      items: items,
    );
    if (context.mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    void openFromKeyboard() {
      final box = context.findRenderObject()! as RenderBox;
      _open(context, box.localToGlobal(Offset(0, box.size.height)));
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.contextMenu): openFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.f10, shift: true):
            openFromKeyboard,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (details) => _open(context, details.globalPosition),
        child: child,
      ),
    );
  }
}
