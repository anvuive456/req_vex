part of 'name_dialog.dart';

class _NameDialogState extends State<NameDialog> {
  late final _name = TextEditingController(text: widget.initial);
  final _collection = TextEditingController();
  late RequestCollection? _destination = widget.destinations?.firstOrNull;

  bool get _needsCollection =>
      widget.destinations != null && _destination == null;
  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (!_needsCollection || _collection.text.trim().isNotEmpty);

  void _submit() {
    if (!_valid) return;
    Navigator.of(context).pop(
      NameChoice(
        _name.text.trim(),
        _destination,
        _needsCollection ? _collection.text.trim() : null,
      ),
    );
  }

  Iterable<({RequestCollection item, String label})> _choices(
    Iterable<RequestCollection> nodes, [
    String parent = '',
  ]) sync* {
    for (final node in nodes) {
      final label = parent.isEmpty ? node.name : '$parent / ${node.name}';
      yield (item: node, label: label);
      yield* _choices(node.folders, label);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _collection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destinations = widget.destinations;
    return DialogFrame(
      title: widget.title,
      children: [
        Text(
          widget.label,
          style: VexTheme.text(size: 12, weight: FontWeight.w600),
        ),
        const SizedBox(height: 5),
        VexInput(
          controller: _name,
          label: widget.label,
          autofocus: true,
          onChanged: () => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        if (destinations != null && destinations.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Collection or folder',
            style: VexTheme.text(size: 12, weight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 130),
            child: ListView(
              primary: false,
              shrinkWrap: true,
              children: [
                for (final choice in _choices(destinations))
                  VexButton(
                    label: choice.label,
                    glyph: LucideIcons300.folder,
                    selected: _destination == choice.item,
                    onPress: () => setState(() => _destination = choice.item),
                    child: Text(choice.label),
                  ),
                VexButton(
                  label: 'New collection',
                  glyph: LucideIcons300.plus,
                  selected: _destination == null,
                  onPress: () => setState(() => _destination = null),
                  child: const Text('New collection'),
                ),
              ],
            ),
          ),
        ],
        if (_needsCollection) ...[
          const SizedBox(height: 12),
          Text(
            'New collection name',
            style: VexTheme.text(size: 12, weight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          VexInput(
            controller: _collection,
            label: 'New collection name',
            onChanged: () => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
        ],
        const SizedBox(height: 17),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            VexButton(
              label: 'Cancel',
              onPress: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 8),
            VexButton(
              label: widget.action,
              primary: true,
              onPress: _valid ? _submit : null,
            ),
          ],
        ),
      ],
    );
  }
}
