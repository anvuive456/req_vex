import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../theme/vex_theme.dart';
import 'variable_suggestions.dart';

part 'input_line_numbers.dart';

class CodeTextField extends StatefulWidget {
  const CodeTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.variables,
    this.lineNumbers = false,
    this.readOnly = false,
    this.inputFormatters,
    this.wrap = true,
    this.bottomInset = 0,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final Map<String, String>? variables;
  final bool lineNumbers;
  final bool readOnly;
  final List<TextInputFormatter>? inputFormatters;
  final bool wrap;
  final double bottomInset;
  final VoidCallback? onChanged;

  @override
  State<CodeTextField> createState() => _CodeTextFieldState();
}

class _CodeTextFieldState extends State<CodeTextField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  final editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);
  final _scroll = ScrollController();
  String? _indexedText;
  List<int> _lineStarts = const [0];

  final _focus = FocusNode();

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = VexTheme.text(code: true, size: 12);
    double sourceWidth = 0;
    if (!widget.wrap) {
      final measure = TextPainter(
        text: TextSpan(text: widget.controller.text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      sourceWidth = measure.width.ceilToDouble();
      measure.dispose();
    }
    final input = AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (widget.lineNumbers && _indexedText != widget.controller.text) {
          _indexedText = widget.controller.text;
          _lineStarts = [
            0,
            for (final match in '\n'.allMatches(_indexedText!)) match.end,
          ];
        }
        final editor = Stack(
          alignment: Alignment.topLeft,
          children: [
            if (widget.controller.text.isEmpty && widget.hint != null)
              IgnorePointer(
                child: Text(
                  widget.hint!,
                  style: style.copyWith(color: VexTheme.subtle),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Align(
              alignment: Alignment.topLeft,
              child: Semantics(
                label: widget.label,
                child: _gestures.buildGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  child: EditableText(
                    key: editableTextKey,
                    controller: widget.controller,
                    readOnly: widget.readOnly,
                    inputFormatters: widget.inputFormatters,
                    scrollController: _scroll,
                    focusNode: _focus,
                    style: style,
                    cursorColor: VexTheme.accent,
                    backgroundCursorColor: VexTheme.subtle,
                    selectionColor: VexTheme.accent.withAlpha(72),
                    maxLines: null,
                    expands: true,
                    keyboardType: TextInputType.multiline,
                    autocorrect: false,
                    smartQuotesType: SmartQuotesType.disabled,
                    smartDashesType: SmartDashesType.disabled,
                    onChanged: (_) => widget.onChanged?.call(),
                    rendererIgnoresPointer: true,
                  ),
                ),
              ),
            ),
          ],
        );
        return Container(
          color: VexTheme.paper,
          padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + widget.bottomInset),
          child: Row(
            children: [
              if (widget.lineNumbers)
                SizedBox(
                  width:
                      MediaQuery.textScalerOf(context).scale(12) *
                          _lineStarts.length.toString().length +
                      12,
                  height: double.infinity,
                  child: ClipRect(
                    child: CustomPaint(
                      painter: _InputLineNumbers(
                        editableTextKey,
                        _scroll,
                        _lineStarts,
                        style,
                        MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: widget.wrap
                    ? editor
                    : LayoutBuilder(
                        builder: (context, bounds) => SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: (sourceWidth + 4).clamp(
                              bounds.maxWidth,
                              double.infinity,
                            ),
                            height: bounds.maxHeight,
                            child: editor,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
    final variables = widget.variables;
    if (variables == null) return input;
    return VariableSuggestions(
      controller: widget.controller,
      focus: _focus,
      editable: editableTextKey,
      variables: variables,
      multiline: true,
      onChanged: widget.onChanged,
      child: input,
    );
  }
}
