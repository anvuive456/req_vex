import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';
import 'variable_suggestions.dart';

part 'vex_input_state.dart';

class VexInput extends StatefulWidget {
  const VexInput({
    required this.controller,
    required this.label,
    this.hint,
    this.code = false,
    this.multiline = false,
    this.height,
    this.tableCell = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.commandFormatter,
    this.variables,
    super.key,
  });

  final TextEditingController controller;
  final TextInputFormatter? commandFormatter;
  final String label;
  final String? hint;
  final bool code;
  final bool multiline;
  final double? height;
  final bool tableCell;
  final bool autofocus;
  final VoidCallback? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Map<String, String>? variables;

  @override
  State<VexInput> createState() => _VexInputState();
}
