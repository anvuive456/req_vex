import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/collection_settings.dart';
import '../../domain/request_collection.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'section_tabs.dart';

class CollectionDetails extends StatefulWidget {
  const CollectionDetails({
    super.key,
    required this.collection,
    required this.onEdited,
    required this.onSave,
  });

  final RequestCollection collection;
  final VoidCallback onEdited;
  final Future<bool> Function(String name, CollectionSettings settings) onSave;

  @override
  State<CollectionDetails> createState() => _CollectionDetailsState();
}

class _CollectionDetailsState extends State<CollectionDetails> {
  late final _name = TextEditingController(text: widget.collection.name);
  late final _description = TextEditingController(text: _settings.description);
  late final _variables = TextEditingController(
    text: _variableText(_settings.variables),
  );
  late final _authKey = TextEditingController(text: _settings.auth.key);
  late final _authValue = TextEditingController(text: _settings.auth.value);
  late final _environments = [
    for (final entry in _settings.environments.entries)
      _EnvironmentEditor(entry.key, _variableText(entry.value)),
  ];
  late _EnvironmentEditor? _active = _environments
      .where((item) => item.name.text == _settings.activeEnvironment)
      .firstOrNull;
  _EnvironmentEditor? _editing;
  late CollectionAuthType _authType = _settings.auth.type;
  int _section = 0;
  bool _saving = false;
  String? _error;
  bool _saved = false;

  CollectionSettings get _settings => widget.collection.settings;

  static String _variableText(Map<String, String> values) =>
      values.entries.map((item) => '${item.key}=${item.value}').join('\n');

  Map<String, String> _parseVariables(String input, String label) {
    final values = <String, String>{};
    final lines = input.split('\n');
    final validKey = RegExp(r'^[\w.-]+$');
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      if (line.trim().isEmpty) continue;
      final separator = line.indexOf('=');
      final key = separator < 0 ? '' : line.substring(0, separator).trim();
      if (!validKey.hasMatch(key) || values.containsKey(key)) {
        throw FormatException(
          '$label, line ${index + 1}. Use a unique name=value entry.',
        );
      }
      values[key] = line
          .substring(separator + 1)
          .replaceFirst(RegExp(r'\r$'), '');
    }
    return Map.unmodifiable(values);
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final CollectionSettings settings;
    try {
      if (name.isEmpty) {
        throw const FormatException('Enter a collection or folder name.');
      }
      final environments = <String, Map<String, String>>{};
      for (final editor in _environments) {
        final profile = editor.name.text.trim();
        if (profile.isEmpty || environments.containsKey(profile)) {
          throw const FormatException('Give every environment a unique name.');
        }
        environments[profile] = _parseVariables(editor.variables.text, profile);
      }
      settings = CollectionSettings(
        description: _description.text.trim(),
        variables: _parseVariables(_variables.text, 'Collection variables'),
        environments: Map.unmodifiable(environments),
        activeEnvironment: _active?.name.text.trim(),
        auth: CollectionAuth(
          type: _authType,
          key: _usesAuthKey ? _authKey.text : '',
          value: _usesAuthValue ? _authValue.text : '',
        ),
      );
    } on FormatException catch (error) {
      setState(() {
        _error = error.message;
        _saved = false;
      });
      return;
    }
    setState(() {
      _saving = true;
      _saved = false;
      _error = null;
    });
    final saved = await widget.onSave(name, settings);
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _saving = false;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _variables,
      _authKey,
      _authValue,
    ]) {
      controller.dispose();
    }
    for (final environment in _environments) {
      environment.dispose();
    }
    super.dispose();
  }

  void _addEnvironment() {
    final used = _environments.map((item) => item.name.text.trim()).toSet();
    var name = 'Environment';
    for (var index = 2; used.contains(name); index++) {
      name = 'Environment $index';
    }
    final editor = _EnvironmentEditor(name, '');
    setState(() {
      if (_environments.isEmpty) _active = editor;
      _environments.add(editor);
      _editing = editor;
    });
    _changed();
  }

  void _removeEnvironment(_EnvironmentEditor editor) {
    setState(() {
      _environments.remove(editor);
      _editing = _environments.firstOrNull;
      if (_active == editor) _active = null;
    });
    _changed();
    WidgetsBinding.instance.addPostFrameCallback((_) => editor.dispose());
  }

  bool get _usesAuthKey => switch (_authType) {
    CollectionAuthType.basic ||
    CollectionAuthType.apiKeyHeader ||
    CollectionAuthType.apiKeyQuery => true,
    _ => false,
  };

  bool get _usesAuthValue =>
      _authType != CollectionAuthType.inherit &&
      _authType != CollectionAuthType.none;

  String _authLabel(CollectionAuthType type) => switch (type) {
    CollectionAuthType.inherit => 'Inherit',
    CollectionAuthType.none => 'No auth',
    CollectionAuthType.bearer => 'Bearer token',
    CollectionAuthType.basic => 'Basic auth',
    CollectionAuthType.apiKeyHeader => 'API key in header',
    CollectionAuthType.apiKeyQuery => 'API key in query',
  };

  void _changed() {
    widget.onEdited();
    if (_saved || _error != null) {
      setState(() {
        _saved = false;
        _error = null;
      });
    }
  }

  Widget _input(
    String label,
    TextEditingController controller, {
    bool multiline = false,
    bool code = false,
    VoidCallback? onChanged,
  }) {
    final input = VexInput(
      key: ObjectKey(controller),
      controller: controller,
      label: label,
      code: code,
      multiline: multiline,
      onChanged: () {
        onChanged?.call();
        _changed();
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(label, style: VexTheme.text(weight: FontWeight.w600)),
        if (multiline) SizedBox(height: 120, child: input) else input,
      ],
    );
  }

  Widget _environmentFields() {
    final editing = _editing ?? _active ?? _environments.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          'The active environment overrides collection variables. Enter one name=value per line.',
          style: VexTheme.text(color: VexTheme.subtle),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final profile in _environments)
              VexButton(
                label: profile.name.text.isEmpty
                    ? 'Unnamed environment'
                    : profile.name.text,
                selected: editing == profile,
                glyph: _active == profile ? LucideIcons300.check : null,
                onPress: () => setState(() => _editing = profile),
                child: Text(
                  profile.name.text.isEmpty
                      ? 'Unnamed environment'
                      : profile.name.text,
                ),
              ),
            VexButton(
              label: 'Add environment',
              outline: true,
              onPress: _addEnvironment,
            ),
          ],
        ),
        if (editing != null) ...[
          _input(
            'Environment name',
            editing.name,
            onChanged: () => setState(() {}),
          ),
          _input(
            'Environment variables',
            editing.variables,
            multiline: true,
            code: true,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              VexButton(
                label: _active == editing
                    ? 'Deactivate environment'
                    : 'Set active',
                outline: true,
                onPress: () {
                  setState(() => _active = _active == editing ? null : editing);
                  _changed();
                },
              ),
              VexButton(
                label: 'Remove environment',
                onPress: () => _removeEnvironment(editing),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _authorizationFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final type in CollectionAuthType.values)
            VexButton(
              label: _authLabel(type),
              selected: _authType == type,
              outline: true,
              onPress: () {
                if (_authType == type) return;
                setState(() => _authType = type);
                _changed();
              },
            ),
        ],
      ),
      if (_usesAuthKey)
        _input(
          _authType == CollectionAuthType.basic ? 'Username' : 'Key name',
          _authKey,
        ),
      if (_usesAuthValue) ...[
        _input(
          switch (_authType) {
            CollectionAuthType.bearer => 'Token',
            CollectionAuthType.basic => 'Password',
            _ => 'Key value',
          },
          _authValue,
          code: true,
        ),
        Text(
          'Use {{variable}} to reference credentials. Values are stored in the local workspace file.',
          style: VexTheme.text(color: VexTheme.subtle),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: VexTheme.paper,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.collection.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VexTheme.text(size: 17, weight: FontWeight.w600),
                ),
              ),
              VexButton(
                label: _saving ? 'Saving…' : 'Save settings',
                primary: true,
                onPress: _saving ? null : _save,
              ),
            ],
          ),
        ),
        SectionTabs(
          labels: const [
            'Overview',
            'Variables',
            'Environments',
            'Authorization',
          ],
          selected: _section,
          onSelect: (section) => setState(() => _section = section),
        ),
        if (_error != null || _saved)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error ?? 'Settings saved.',
                style: VexTheme.text(
                  color: _error == null ? VexTheme.success : VexTheme.error,
                ),
              ),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ExcludeFocus(
                  excluding: _saving,
                  child: IgnorePointer(
                    ignoring: _saving,
                    child: switch (_section) {
                      0 => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          _input('Name', _name),
                          _input('Description', _description, multiline: true),
                        ],
                      ),
                      1 => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 8,
                        children: [
                          Text(
                            'Enter one name=value per line. Reference it with {{name}}.',
                            style: VexTheme.text(color: VexTheme.subtle),
                          ),
                          _input(
                            'Collection variables',
                            _variables,
                            multiline: true,
                            code: true,
                          ),
                        ],
                      ),
                      2 => _environmentFields(),
                      _ => _authorizationFields(),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _EnvironmentEditor {
  _EnvironmentEditor(String name, String variables)
    : name = TextEditingController(text: name),
      variables = TextEditingController(text: variables);

  final TextEditingController name;
  final TextEditingController variables;

  void dispose() {
    name.dispose();
    variables.dispose();
  }
}
