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
    return AnimatedBuilder(
      animation: Listenable.merge([_focus, widget.controller]),
      builder: (context, _) => Container(
        height: widget.multiline ? null : (widget.tableCell ? 40 : 36),
        decoration: BoxDecoration(
          color: VexTheme.paper,
          border: Border.all(
            color: _focus.hasFocus
                ? VexTheme.accent
                : widget.tableCell
                ? VexTheme.paper.withAlpha(0)
                : VexTheme.line,
          ),
          borderRadius: widget.tableCell
              ? BorderRadius.zero
              : BorderRadius.circular(VexTheme.controlRadius),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: widget.tableCell ? 11 : 12,
          vertical: widget.multiline ? 12 : 0,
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
                    selectionColor: VexTheme.active,
                    maxLines: widget.multiline ? null : 1,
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
  }
}
