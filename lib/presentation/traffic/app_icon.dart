import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../theme/vex_theme.dart';

/// An application's icon, or a generic window glyph when it has none.
class AppIcon extends StatelessWidget {
  const AppIcon(this.image, {super.key});

  final Uint8List? image;

  @override
  Widget build(BuildContext context) => switch (image) {
    final bytes? => Image.memory(
      bytes,
      width: VexTheme.iconSize,
      height: VexTheme.iconSize,
    ),
    null => const Icon(
      LucideIcons300.appWindow,
      size: VexTheme.iconSize,
      color: VexTheme.subtle,
    ),
  };
}
