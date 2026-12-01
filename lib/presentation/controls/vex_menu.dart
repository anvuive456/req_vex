import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';
import 'vex_button.dart';

class VexMenuItem<T extends Object> {
  const VexMenuItem({
    required this.label,
    required this.value,
    this.glyph,
    this.child,
    this.selected = false,
  });

  final String label;
  final T value;
  final IconData? glyph;
  final Widget? child;
  final bool selected;
}

Future<T?> showVexMenu<T extends Object>({
  required BuildContext context,
  required Offset position,
  required List<VexMenuItem<T>> items,
  double width = 188,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close menu',
  barrierColor: const Color(0x00000000),
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => CustomSingleChildLayout(
    delegate: _MenuLayout(position, width),
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Focus(
        autofocus: true,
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
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                for (final item in items)
                  VexButton(
                    label: item.label,
                    glyph: item.glyph,
                    centerLabel: false,
                    selected: item.selected,
                    onPress: () => Navigator.of(context).pop(item.value),
                    child:
                        item.child ??
                        (item.glyph == null ? null : Text(item.label)),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout(this.position, this.width);

  static const _margin = 8.0;
  final Offset position;
  final double width;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final bounds = constraints.deflate(const EdgeInsets.all(_margin)).loosen();
    final constrainedWidth = bounds.constrainWidth(width);
    return bounds.tighten(width: constrainedWidth);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxX = size.width - childSize.width - _margin;
    final maxY = size.height - childSize.height - _margin;
    final y = position.dy <= maxY
        ? position.dy
        : position.dy - childSize.height;
    return Offset(
      position.dx.clamp(_margin, maxX.clamp(_margin, double.infinity)),
      y.clamp(_margin, maxY.clamp(_margin, double.infinity)),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      position != oldDelegate.position || width != oldDelegate.width;
}
