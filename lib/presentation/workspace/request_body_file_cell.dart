import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';

class RequestBodyFileCell extends StatefulWidget {
  const RequestBodyFileCell({
    super.key,
    required this.row,
    required this.path,
    required this.pickFile,
    required this.onSelected,
  });

  final int row;
  final String path;
  final Future<XFile?> Function() pickFile;
  final ValueChanged<String> onSelected;

  @override
  State<RequestBodyFileCell> createState() => _RequestBodyFileCellState();
}

class _RequestBodyFileCellState extends State<RequestBodyFileCell> {
  bool _picking = false;
  bool _failed = false;

  Future<void> _choose() async {
    setState(() {
      _picking = true;
      _failed = false;
    });
    try {
      final file = await widget.pickFile();
      if (mounted && file != null) widget.onSelected(file.path);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filename = widget.path.isEmpty
        ? null
        : File(widget.path).uri.pathSegments.lastOrNull ?? widget.path;
    final label = _failed
        ? 'Could not open file picker'
        : filename ?? 'Choose file';
    return VexButton(
      label:
          'Choose file for body field ${widget.row}${filename == null ? '' : ', $filename'}',
      glyph: LucideIcons300.paperclip,
      height: 30,
      centerLabel: false,
      padding: const EdgeInsets.symmetric(
        horizontal: VexTheme.tableCellHorizontalPadding,
      ),
      onPress: _picking ? null : _choose,
      child: Text(label, overflow: TextOverflow.ellipsis),
    );
  }
}
