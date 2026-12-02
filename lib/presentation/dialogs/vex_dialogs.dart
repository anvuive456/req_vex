import 'package:flutter/widgets.dart';

import '../../domain/request_collection.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'dialog_frame.dart';
import 'name_choice.dart';
import 'name_dialog.dart';

/// Shows a modal dialog over a dimmed shell that closes when the barrier is
/// tapped.
Future<T?> showVexDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String barrierLabel = 'Cancel',
}) => showGeneralDialog<T>(
  context: context,
  barrierLabel: barrierLabel,
  barrierDismissible: true,
  barrierColor: VexTheme.shell.withAlpha(0x60),
  pageBuilder: (context, _, _) => builder(context),
);

/// Resolves to true only when the user selects [action].
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String description,
  required String action,
}) async =>
    await showVexDialog<bool>(
      context,
      builder: (context) => DialogFrame(
        title: title,
        children: [
          Text(description, style: VexTheme.text(color: VexTheme.subtle)),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              VexButton(
                label: 'Cancel',
                onPress: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(width: 8),
              VexButton(
                label: action,
                primary: true,
                onPress: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ],
      ),
    ) ==
    true;

Future<void> showMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
}) => showVexDialog<void>(
  context,
  barrierLabel: 'Dismiss',
  builder: (context) => DialogFrame(
    title: title,
    children: [
      Text(message, style: VexTheme.text(color: VexTheme.subtle)),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerRight,
        child: VexButton(
          label: 'OK',
          primary: true,
          onPress: () => Navigator.of(context).pop(),
        ),
      ),
    ],
  ),
);

Future<NameChoice?> showNameDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  String initial = '',
  List<RequestCollection>? destinations,
}) => showVexDialog<NameChoice>(
  context,
  builder: (context) => NameDialog(
    title: title,
    label: label,
    action: action,
    initial: initial,
    destinations: destinations,
  ),
);
