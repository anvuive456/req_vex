part of 'splitter.dart';

class _SplitterState extends State<Splitter> {
  bool _highlight = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Resize request and response panes',
    onIncrease: () => widget.onMove(24),
    onDecrease: () => widget.onMove(-24),
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            widget.onMove(-24),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            widget.onMove(24),
      },
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.resizeColumn,
        onShowHoverHighlight: (value) => setState(() => _highlight = value),
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (event) => widget.onMove(event.delta.dx),
          child: ColoredBox(
            color: _focused || _highlight ? VexTheme.active : VexTheme.rail,
            child: SizedBox(
              width: 12,
              height: double.infinity,
              child: Center(
                child: Container(
                  width: _focused || _highlight ? 2 : 1,
                  color: _focused || _highlight
                      ? VexTheme.accent
                      : VexTheme.line,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
