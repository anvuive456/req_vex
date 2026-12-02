import 'dart:async';

import 'package:flutter/foundation.dart' show compute, setEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/re_highlight.dart' show Mode;

import '../../application/collection_request_context.dart';
import '../theme/code_editor_theme.dart';
import '../theme/vex_theme.dart';
import 'json_body_formatter.dart';
import 'script_suggestions.dart';
import 'syntax_chunks.dart';
import 'syntax_diagnostic.dart';
import 'variable_suggestions.dart';

enum CodeLanguage { javascript, json }

class SyntaxEditor extends StatefulWidget {
  const SyntaxEditor({
    super.key,
    required this.controller,
    required this.language,
    required this.label,
    this.hint,
    this.variables,
    this.environmentVariables = const {},
    this.lineNumbers = false,
    this.readOnly = false,
    this.wrap = true,
    this.bottomInset = 0,
    this.onChanged,
  });

  final TextEditingController controller;
  final CodeLanguage language;
  final String label;
  final String? hint;
  final Map<String, String>? variables;
  final Set<String> environmentVariables;
  final bool lineNumbers;
  final bool readOnly;
  final bool wrap;
  final double bottomInset;
  final VoidCallback? onChanged;

  @override
  State<SyntaxEditor> createState() => _SyntaxEditorState();
}

class _SyntaxEditorState extends State<SyntaxEditor> {
  // Match JSON literals directly so the renderer receives the literal scope.
  static final _jsonMode = langJson.copyWith(
    Mode(
      contains: [
        // re_highlight types `contains` as dynamic; JSON's is a list of modes.
        for (final mode in langJson.contains as List<Mode>)
          if (mode.beginKeywords == null) mode,
        Mode(className: 'literal', match: r'\b(?:true|false|null)\b'),
      ],
    ),
  );

  static const _foldIndicatorWidth = 16.0;
  static final _commentFormatter = DefaultCodeCommentFormatter(
    singleLinePrefix: '//',
    multiLinePrefix: '/*',
    multiLineSuffix: '*/',
  );

  final _focus = FocusNode();
  final _lineNumbers = GlobalKey();
  late final CodeLineEditingController _editor;
  late final String _lineBreak;
  late CodeLines _lines;
  late String _text;
  bool _synchronizing = false;
  Timer? _validationTimer;
  String? _validationSource;
  int _validationRevision = 0;
  SyntaxDiagnostic? _diagnostic;
  Map<int, JavaScriptVariableLine> _javascriptVariables = const {};
  bool _showingSuggestions = false;
  late final _shortcuts = _VariableShortcuts(() => _showingSuggestions);

  @override
  void initState() {
    super.initState();
    final source = widget.controller.text;
    final lineBreak = source.contains('\r\n')
        ? TextLineBreak.crlf
        : source.contains('\r') && !source.contains('\n')
        ? TextLineBreak.cr
        : TextLineBreak.lf;
    _lineBreak = lineBreak.value;
    _editor = CodeLineEditingController(
      options: CodeLineOptions(lineBreak: lineBreak),
      spanBuilder: _buildVariableSpan,
    );
    _setEditorValue(widget.controller.value);
    _editor.clearHistory();
    widget.controller.addListener(_sourceChanged);
    _scheduleSyntaxCheck();
  }

  @override
  void didUpdateWidget(covariant SyntaxEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sourceChanged);
      _updateEditor();
      widget.controller.addListener(_sourceChanged);
    }
    if (oldWidget.language != widget.language ||
        oldWidget.readOnly != widget.readOnly ||
        (oldWidget.variables == null) != (widget.variables == null)) {
      _validationSource = null;
    }
    if (!setEquals(
      oldWidget.environmentVariables,
      widget.environmentVariables,
    )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _editor.forceRepaint();
      });
    }
    _scheduleSyntaxCheck();
  }

  @override
  void dispose() {
    _validationTimer?.cancel();
    widget.controller.removeListener(_sourceChanged);
    _editor.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sourceChanged() {
    _updateEditor();
    _scheduleSyntaxCheck();
  }

  void _scheduleSyntaxCheck() {
    final value = widget.controller.value;
    final source = widget.readOnly || !value.composing.isCollapsed
        ? ''
        : value.text;
    if (_validationSource == source) return;
    _validationSource = source;
    final revision = ++_validationRevision;
    _validationTimer?.cancel();
    if (_diagnostic != null) setState(() => _diagnostic = null);
    if (source.trim().isEmpty) return;

    _validationTimer = Timer(const Duration(milliseconds: 250), () async {
      final SyntaxDiagnostic? diagnostic;
      if (widget.language == CodeLanguage.javascript) {
        final result = await compute(analyzeJavaScript, source);
        if (!mounted || revision != _validationRevision) return;
        _javascriptVariables = result.variables;
        _editor.forceRepaint();
        diagnostic = result.diagnostic;
      } else {
        final error = JsonBodyFormatter.syntaxError(
          source,
          variables: widget.variables != null,
        );
        diagnostic = error == null
            ? null
            : SyntaxDiagnostic.at(source, error.offset ?? 0, error.message);
      }
      if (!mounted || revision != _validationRevision) return;
      if (diagnostic != null) setState(() => _diagnostic = diagnostic);
    });
  }

  void _updateEditor() {
    if (_synchronizing) return;
    _synchronizing = true;
    try {
      _editor.runRevocableOp(() => _setEditorValue(widget.controller.value));
    } finally {
      _synchronizing = false;
    }
  }

  void _setEditorValue(TextEditingValue value) {
    final lines = CodeLines.fromText(value.text);
    CodeLinePosition position(int offset, TextAffinity affinity) {
      final prefix = value.text.substring(
        0,
        offset.clamp(0, value.text.length),
      );
      final before = prefix.textLines;
      return CodeLinePosition(
        index: before.length - 1,
        offset: before.last.length,
        affinity: affinity,
      );
    }

    final selection = value.selection;
    final base = position(selection.baseOffset, selection.affinity);
    final extent = position(selection.extentOffset, selection.affinity);
    _editor.value = CodeLineEditingValue(
      codeLines: lines,
      selection: CodeLineSelection(
        baseIndex: base.index,
        baseOffset: base.offset,
        baseAffinity: base.affinity,
        extentIndex: extent.index,
        extentOffset: extent.offset,
        extentAffinity: extent.affinity,
      ),
    );
    _lines = _editor.codeLines;
    _text = _editor.text;
  }

  void _updateSource(CodeLineEditingValue value) {
    if (_synchronizing || widget.readOnly) return;
    final previousText = _text;
    if (!identical(_lines, value.codeLines)) {
      _lines = value.codeLines;
      _text = _editor.text;
    }
    final old = widget.controller.value;
    final selection = value.selection;
    int offset(CodeLinePosition position) {
      var offset = position.offset;
      for (var index = 0; index < position.index; index++) {
        final line = value.codeLines[index];
        offset += line.charCount + line.lineCount * _lineBreak.length;
      }
      return offset;
    }

    // Keep the original line endings in the draft until the user edits it.
    if (previousText == _text && old.text != _text) return;
    final base = offset(selection.base);
    final extent = offset(selection.extent);
    final composing = value.composing;
    final lineStart = base - selection.baseOffset;
    final next = TextEditingValue(
      text: _text,
      selection: TextSelection(
        baseOffset: base,
        extentOffset: extent,
        affinity: selection.extentAffinity,
      ),
      composing: composing.isValid
          ? TextRange(
              start: lineStart + composing.start,
              end: lineStart + composing.end,
            )
          : TextRange.empty,
    );
    final edited = old.text != next.text;
    final formatted = edited && widget.variables != null
        ? const JsonBodyFormatter().formatEditUpdate(old, next)
        : next;
    _synchronizing = true;
    try {
      if (formatted.text != next.text) _setEditorValue(formatted);
      widget.controller.value = formatted;
    } finally {
      _synchronizing = false;
    }
    if (edited) widget.onChanged?.call();
  }

  TextSpan _buildVariableSpan({
    required BuildContext context,
    required int index,
    required CodeLine codeLine,
    required TextSpan textSpan,
    required TextStyle style,
  }) {
    final text = codeLine.text;
    final javascript = widget.language == CodeLanguage.javascript;
    final variableLine = javascript
        ? _javascriptVariables[_editor.index2lineIndex(index)]
        : null;
    final Iterable<VariableRange> ranges;
    if (javascript && variableLine?.text == text) {
      ranges = variableLine!.ranges;
    } else if (!javascript && widget.variables != null) {
      ranges = CollectionRequestContext.placeholder
          .allMatches(text)
          .map(
            (match) =>
                (start: match.start, end: match.end, requestVariable: match[1]),
          );
    } else {
      return textSpan;
    }
    final matches = ranges.iterator;
    var hasMatch = matches.moveNext();
    if (!hasMatch) return textSpan;

    final spans = <TextSpan>[];
    var spanStart = 0;
    var emittedUntil = 0;
    textSpan.visitChildren((span) {
      final end = spanStart + ((span as TextSpan).text?.length ?? 0);
      var start = emittedUntil > spanStart ? emittedUntil : spanStart;
      while (hasMatch && matches.current.start < end) {
        final match = matches.current;
        final environment = widget.environmentVariables.contains(
          match.requestVariable,
        );
        final color = span.style?.color;
        final keepStyle = javascript
            ? !environment && color != null && color != VexTheme.ink
            : color == CodeEditorTheme.comment.color;
        if (keepStyle) {
          hasMatch = matches.moveNext();
          continue;
        }
        if (start < match.start) {
          spans.add(
            TextSpan(
              text: text.substring(start, match.start),
              style: span.style,
            ),
          );
        }
        spans.add(
          TextSpan(
            text: text.substring(match.start, match.end),
            style: switch ((javascript, environment)) {
              (true, true) => CodeEditorTheme.environmentVariable,
              (true, false) => CodeEditorTheme.variable,
              (false, true) => CodeEditorTheme.environmentPlaceholder,
              (false, false) => CodeEditorTheme.placeholder,
            },
          ),
        );
        start = match.end;
        hasMatch = matches.moveNext();
      }
      if (start < end) {
        spans.add(
          TextSpan(text: text.substring(start, end), style: span.style),
        );
      }
      emittedUntil = start;
      spanStart = end;
      return true;
    });
    return TextSpan(style: style, children: spans);
  }

  Rect? _caretRect() {
    final gutter = _lineNumbers.currentWidget as DefaultCodeLineNumber?;
    final box = _lineNumbers.currentContext?.findRenderObject() as RenderBox?;
    if (gutter == null || box == null || !box.hasSize) return null;
    final position = _editor.selection.extent;
    final paragraphs = gutter.notifier.value?.paragraphs ?? const [];
    for (final paragraph in paragraphs) {
      if (paragraph.index != position.index) continue;
      final caret = paragraph.getOffset(position);
      if (caret == null) return null;
      final origin = box.localToGlobal(
        Offset(box.size.width + _foldIndicatorWidth + 8, 0),
      );
      return (origin + paragraph.offset + caret) &
          Size(0, paragraph.preferredLineHeight);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final variables = widget.variables;
    if (variables == null) {
      final editor = _buildEditor();
      return widget.language == CodeLanguage.javascript && !widget.readOnly
          ? ScriptSuggestions(child: editor)
          : editor;
    }
    return VariableSuggestions(
      controller: widget.controller,
      focus: _focus,
      variables: variables,
      multiline: true,
      caretRect: _caretRect,
      onChanged: widget.onChanged,
      editorBuilder: (_, showing) {
        _showingSuggestions = showing;
        return _buildEditor();
      },
    );
  }

  Widget _buildEditor() {
    final diagnostic = _diagnostic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _codeEditor(hasDiagnostic: diagnostic != null)),
        if (diagnostic != null)
          Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, 8 + widget.bottomInset),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Line ${diagnostic.line}, column ${diagnostic.column} · ${diagnostic.message}',
                style: VexTheme.text(size: 12, color: VexTheme.error),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }

  Widget _codeEditor({required bool hasDiagnostic}) => Semantics(
    label: widget.label,
    child: CodeEditor(
      controller: _editor,
      focusNode: _focus,
      autofocus: false,
      readOnly: widget.readOnly,
      wordWrap: widget.wrap,
      autocompleteSymbols: false,
      onChanged: _updateSource,
      hint: widget.hint,
      margin: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        hasDiagnostic ? 4 : 12 + widget.bottomInset,
      ),
      padding: EdgeInsets.zero,
      shortcutsActivatorsBuilder: widget.variables == null ? null : _shortcuts,
      chunkAnalyzer: widget.language == CodeLanguage.javascript
          ? const SyntaxChunks(javascript: true)
          : const SyntaxChunks(javascript: false),
      commentFormatter: widget.readOnly ? null : _commentFormatter,
      indicatorBuilder: (context, controller, chunks, notifier) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.lineNumbers)
              DefaultCodeLineNumber(
                key: _lineNumbers,
                controller: controller,
                notifier: notifier,
                textStyle: VexTheme.text(
                  color: VexTheme.subtle,
                  code: true,
                ).copyWith(height: CodeEditorTheme.lineHeight),
              ),
            DefaultCodeChunkIndicator(
              width: _foldIndicatorWidth,
              controller: chunks,
              notifier: notifier,
              painter: DefaultCodeChunkIndicatorPainter(color: VexTheme.subtle),
            ),
          ],
        ),
      ),
      style: CodeEditorStyle(
        fontFamily: VexTheme.mono,
        fontSize: CodeEditorTheme.fontSize,
        fontHeight: CodeEditorTheme.lineHeight,
        backgroundColor: VexTheme.paper,
        textColor: VexTheme.ink,
        hintTextColor: VexTheme.subtle,
        cursorColor: VexTheme.accent,
        selectionColor: VexTheme.active,
        codeTheme: CodeHighlightTheme(
          languages: switch (widget.language) {
            CodeLanguage.javascript => {'javascript': langJavascript.themeMode},
            CodeLanguage.json => {'json': _jsonMode.themeMode},
          },
          theme: widget.language == CodeLanguage.javascript
              ? CodeEditorTheme.javascript
              : CodeEditorTheme.json,
        ),
      ),
    ),
  );
}

class _VariableShortcuts extends DefaultCodeShortcutsActivatorsBuilder {
  const _VariableShortcuts(this.suggestionsOpen);

  final bool Function() suggestionsOpen;

  @override
  List<ShortcutActivator>? build(CodeShortcutType type) {
    final shortcuts = super.build(type);
    return switch (type) {
      CodeShortcutType.cursorMoveUp ||
      CodeShortcutType.cursorMoveDown ||
      CodeShortcutType.newLine ||
      CodeShortcutType.indent ||
      CodeShortcutType.esc =>
        shortcuts
            ?.map((shortcut) => _EditorActivator(shortcut, suggestionsOpen))
            .toList(),
      _ => shortcuts,
    };
  }
}

class _EditorActivator implements ShortcutActivator {
  const _EditorActivator(this.shortcut, this.suggestionsOpen);

  final ShortcutActivator shortcut;
  final bool Function() suggestionsOpen;

  @override
  Iterable<LogicalKeyboardKey>? get triggers => shortcut.triggers;

  @override
  String debugDescribeKeys() => shortcut.debugDescribeKeys();

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      !suggestionsOpen() && shortcut.accepts(event, state);
}
