import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

part 'vex_button_state.dart';

class VexButton extends StatefulWidget {
  const VexButton({
    required this.label,
    required this.onPress,
    this.glyph,
    this.child,
    this.selected = false,
    this.fillSelection = true,
    this.primary = false,
    this.dark = false,
    this.outline = false,
    this.backgroundColor,
    this.height = 32,
    this.padding,
    this.centerLabel = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPress;
  final IconData? glyph;
  final Widget? child;
  final bool selected;
  final bool fillSelection;
  final bool primary;
  final bool dark;
  final bool outline;
  final Color? backgroundColor;
  final double height;
  final EdgeInsetsGeometry? padding;
  final bool centerLabel;

  @override
  State<VexButton> createState() => _VexButtonState();
}
