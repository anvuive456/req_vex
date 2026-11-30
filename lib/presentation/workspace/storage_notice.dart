import 'package:flutter/widgets.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';

class StorageNotice extends StatelessWidget {
  const StorageNotice({super.key, required this.message, required this.retry});

  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFFFFE5DD),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(message, style: VexTheme.text(color: VexTheme.error)),
        ),
        VexButton(label: 'Retry', onPress: retry),
      ],
    ),
  );
}
