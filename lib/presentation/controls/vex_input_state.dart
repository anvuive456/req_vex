part of 'vex_input.dart';

class _VexInputState extends State<VexInput>
    implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  final editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = VexTheme.text(code: widget.code, size: widget.code ? 12 : 13);
    final input = AnimatedBuilder(
      animation: Listenable.merge([_focus, widget.controller]),
      builder: (context, _) => Container(
        height: widget.multiline
            ? null
            : widget.height ?? (widget.tableCell ? 40 : 36),
        decoration: widget.tableCell
            ? BoxDecoration(
                color: _focus.hasFocus ? VexTheme.active : VexTheme.paper,
              )
            : BoxDecoration(
                color: VexTheme.paper,
                border: Border.all(
                  color: _focus.hasFocus ? VexTheme.accent : VexTheme.line,
                ),
                borderRadius: BorderRadius.circular(VexTheme.controlRadius),
              ),
        padding: widget.tableCell
            ? const EdgeInsets.symmetric(
                horizontal: VexTheme.tableCellHorizontalPadding,
              )
            : EdgeInsets.fromLTRB(
                12,
                widget.multiline ? 12 : 0,
                12,
                widget.multiline ? 12 : 0,
              ),
        child: Stack(
          alignment: widget.multiline
              ? Alignment.topLeft
              : Alignment.centerLeft,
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
              alignment: widget.multiline
                  ? Alignment.topLeft
                  : Alignment.centerLeft,
              child: Semantics(
                label: widget.label,
                child: _gestures.buildGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  child: EditableText(
                    key: editableTextKey,
                    controller: widget.controller,
                    focusNode: _focus,
                    autofocus: widget.autofocus,
                    style: style,
                    cursorColor: VexTheme.accent,
                    backgroundCursorColor: VexTheme.subtle,
                    selectionColor: VexTheme.accent.withAlpha(72),
                    maxLines:
                        widget.multiline || widget.commandFormatter != null
                        ? null
                        : 1,
                    inputFormatters: [
                      if (widget.commandFormatter case final formatter?) ...[
                        formatter,
                        FilteringTextInputFormatter.singleLineFormatter,
                      ],
                    ],
                    textInputAction: widget.commandFormatter == null
                        ? null
                        : TextInputAction.done,
                    expands: widget.multiline,
                    keyboardType: widget.multiline
                        ? TextInputType.multiline
                        : TextInputType.text,
                    autocorrect: !widget.code,
                    smartQuotesType: widget.code
                        ? SmartQuotesType.disabled
                        : SmartQuotesType.enabled,
                    smartDashesType: widget.code
                        ? SmartDashesType.disabled
                        : SmartDashesType.enabled,
                    onChanged: (_) => widget.onChanged?.call(),
                    onSubmitted: widget.onSubmitted,
                    rendererIgnoresPointer: true,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final variables = widget.variables;
    if (variables == null) return input;
    return VariableSuggestions(
      controller: widget.controller,
      focus: _focus,
      editable: editableTextKey,
      variables: variables,
      multiline: widget.multiline,
      onChanged: widget.onChanged,
      child: input,
    );
  }
}
