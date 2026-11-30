import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class DialogFrame extends StatelessWidget {
  const DialogFrame({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 405),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
          },
          child: Focus(
            autofocus: true,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: VexTheme.paper,
                border: Border.all(color: VexTheme.line),
                borderRadius: BorderRadius.circular(9),
              ),
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: VexTheme.text(size: 18, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
