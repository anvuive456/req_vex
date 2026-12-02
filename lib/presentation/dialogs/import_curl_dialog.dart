import 'package:flutter/widgets.dart';

import '../../application/curl_request.dart';
import '../../domain/request_data.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'dialog_frame.dart';

class ImportCurlDialog extends StatefulWidget {
  const ImportCurlDialog({super.key});

  @override
  State<ImportCurlDialog> createState() => _ImportCurlDialogState();
}

class _ImportCurlDialogState extends State<ImportCurlDialog> {
  final _command = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  void _import() {
    try {
      Navigator.of(context).pop<RequestData>(CurlRequest.parse(_command.text));
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => DialogFrame(
    title: 'Import cURL',
    children: [
      SizedBox(
        height: 156,
        child: VexInput(
          controller: _command,
          label: 'cURL command',
          hint: 'Paste a cURL command in Bash syntax',
          code: true,
          multiline: true,
          onChanged: () => setState(() => _error = null),
        ),
      ),
      if (_error case final String error) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(error, style: VexTheme.text(color: VexTheme.error)),
        ),
      ],
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          VexButton(
            label: 'Cancel',
            onPress: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          VexButton(
            label: 'Import',
            primary: true,
            onPress: _command.text.trim().isEmpty ? null : _import,
          ),
        ],
      ),
    ],
  );
}
