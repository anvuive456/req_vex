import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class MethodLabel extends StatelessWidget {
  const MethodLabel(this.method, {super.key});

  final String method;

  @override
  Widget build(BuildContext context) => Text(
    method,
    overflow: TextOverflow.ellipsis,
    style: VexTheme.text(
      size: 11,
      code: true,
      color: VexTheme.subtle,
      weight: FontWeight.w500,
    ),
  );
}
