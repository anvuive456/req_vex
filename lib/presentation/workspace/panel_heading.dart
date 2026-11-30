import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class PanelHeading extends StatelessWidget {
  const PanelHeading({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: VexTheme.text(size: 16, weight: FontWeight.w500),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}
