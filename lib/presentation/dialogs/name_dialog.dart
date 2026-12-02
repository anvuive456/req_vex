import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/request_collection.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'dialog_frame.dart';
import 'name_choice.dart';

part 'name_dialog_state.dart';

class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.label,
    required this.action,
    required this.initial,
    this.destinations,
  });

  final String title;
  final String label;
  final String action;
  final String initial;
  final List<RequestCollection>? destinations;

  @override
  State<NameDialog> createState() => _NameDialogState();
}
