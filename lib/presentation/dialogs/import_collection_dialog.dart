import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'dialog_frame.dart';

class ImportCollectionDialog extends StatefulWidget {
  const ImportCollectionDialog({super.key, required this.load});

  final Future<ImportedCollection> Function(CollectionImportSource, String)
  load;

  @override
  State<ImportCollectionDialog> createState() => _ImportCollectionDialogState();
}

class _ImportCollectionDialogState extends State<ImportCollectionDialog> {
  final _url = TextEditingController();
  final _text = TextEditingController();
  CollectionImportSource _source = CollectionImportSource.postman;
  XFile? _file;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _url.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _chooseFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Postman JSON',
            extensions: ['json'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (mounted && file != null) setState(() => _file = file);
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Could not open the file picker.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _input => switch (_source) {
    CollectionImportSource.postman => _file?.path ?? '',
    CollectionImportSource.url => _url.text.trim(),
    CollectionImportSource.text => _text.text.trim(),
  };

  Future<void> _submit() async {
    if (_busy || _input.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final collection = await widget.load(_source, _input);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(collection);
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = 'Could not import this collection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DialogFrame(
    title: 'Import collection',
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final source in CollectionImportSource.values)
            VexButton(
              label: switch (source) {
                CollectionImportSource.postman => 'Postman',
                CollectionImportSource.url => 'OpenAPI URL',
                CollectionImportSource.text => 'Text',
              },
              selected: _source == source,
              onPress: _busy
                  ? null
                  : () => setState(() {
                      _source = source;
                      _error = null;
                    }),
            ),
        ],
      ),
      const SizedBox(height: 12),
      switch (_source) {
        CollectionImportSource.postman => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _file?.name ??
                  'Choose a Postman Collection v2 or v2.1 JSON file.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: VexTheme.text(color: VexTheme.subtle),
            ),
            const SizedBox(height: 8),
            VexButton(
              label: 'Choose file',
              outline: true,
              onPress: _busy ? null : _chooseFile,
              child: const Text('Choose file'),
            ),
          ],
        ),
        CollectionImportSource.url => VexInput(
          controller: _url,
          label: 'OpenAPI document URL',
          hint: 'https://example.com/openapi.yaml',
          code: true,
          onChanged: _inputChanged,
          onSubmitted: (_) => _submit(),
        ),
        CollectionImportSource.text => SizedBox(
          height: 156,
          child: VexInput(
            controller: _text,
            label: 'Collection document text',
            hint: 'Paste Postman JSON or OpenAPI JSON or YAML',
            code: true,
            multiline: true,
            onChanged: _inputChanged,
          ),
        ),
      },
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
            label: _busy ? 'Working…' : 'Import',
            primary: true,
            onPress: _busy || _input.isEmpty ? null : _submit,
          ),
        ],
      ),
    ],
  );

  void _inputChanged() => setState(() => _error = null);
}
