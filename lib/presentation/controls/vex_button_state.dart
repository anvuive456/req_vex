part of 'vex_button.dart';

class _VexButtonState extends State<VexButton> {
  bool _hover = false;
  bool _focus = false;
  bool _pressed = false;

  static const _transitionCurve = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPress != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140);
    final foreground = !enabled && !widget.primary
        ? VexTheme.subtle
        : widget.primary
        ? VexTheme.paper
        : widget.dark
        ? VexTheme.shellText
        : widget.selected
        ? VexTheme.accent
        : VexTheme.ink;
    final highlight = widget.dark ? VexTheme.shellBorder : VexTheme.active;
    final background = switch ((widget.primary, widget.dark, enabled)) {
      (true, _, false) => VexTheme.subtle,
      (true, _, true) =>
        _pressed
            ? VexTheme.accentPressed
            : _hover
            ? VexTheme.accentHover
            : VexTheme.accent,
      (_, true, _) when widget.selected || (_hover && enabled) => highlight,
      (_, _, _)
          when (widget.selected && widget.fillSelection) ||
              (_hover && enabled) =>
        highlight,
      _ => widget.backgroundColor ?? highlight.withAlpha(0),
    };
    final focusBorder = widget.dark || widget.primary
        ? VexTheme.shellMuted
        : VexTheme.accent;
    final border = _focus
        ? focusBorder
        : widget.outline
        ? (widget.dark ? VexTheme.shellBorder : VexTheme.line)
        : focusBorder.withAlpha(0);

    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected ? true : null,
      label: widget.label,
      onTap: widget.onPress,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowHoverHighlight: (value) => setState(() => _hover = value),
        onShowFocusHighlight: (value) => setState(() => _focus = value),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPress?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPress,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedContainer(
            duration: duration,
            curve: _transitionCurve,
            height: widget.height,
            padding:
                widget.padding ??
                EdgeInsets.symmetric(
                  horizontal: widget.child == null && widget.glyph != null
                      ? 7
                      : 8,
                ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(VexTheme.controlRadius),
              border: Border.all(color: border),
            ),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: foreground),
              duration: duration,
              curve: _transitionCurve,
              builder: (context, color, child) => IconTheme(
                data: IconThemeData(color: color, size: VexTheme.iconSize),
                child: DefaultTextStyle(
                  style: VexTheme.text(
                    color: color ?? foreground,
                    size: 12,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: child!,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: widget.centerLabel
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  if (widget.glyph case final glyph?) Icon(glyph),
                  if (widget.glyph != null && widget.child != null)
                    const SizedBox(width: 8),
                  if (widget.child case final child?) Flexible(child: child),
                  if (widget.glyph == null && widget.child == null)
                    Flexible(child: Text(widget.label)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
