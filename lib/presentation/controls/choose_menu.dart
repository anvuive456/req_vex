import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';
import 'vex_button.dart';

Future<String?> chooseMenu(
  BuildContext context,
  List<String> items,
  String current,
) {
  final box = context.findRenderObject()! as RenderBox;
  final screen = MediaQuery.sizeOf(context);
  final origin = box.localToGlobal(Offset(0, box.size.height + 5));
  final width = box.size.width.clamp(122.0, 230.0);
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => Stack(
      children: [
        Positioned(
          left: origin.dx.clamp(
            8.0,
            (screen.width - width - 8).clamp(8.0, screen.width),
          ),
          top: origin.dy,
          width: width,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: VexTheme.paper,
              border: Border.all(color: VexTheme.line),
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x29000000),
                  offset: Offset(0, 6),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  for (final item in items)
                    VexButton(
                      label: item,
                      centerLabel: false,
                      selected: item == current,
                      onPress: () => Navigator.of(context).pop(item),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
