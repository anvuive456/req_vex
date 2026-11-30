import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class RailNote extends StatelessWidget {
  const RailNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => ListView(
    primary: false,
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    children: [
      Text(text, style: VexTheme.text(size: 12, color: VexTheme.subtle)),
    ],
  );
}
