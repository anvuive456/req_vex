import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

import '../theme/vex_theme.dart';
import 'vex_button.dart';

class VariableSuggestions extends StatefulWidget {
  const VariableSuggestions({
    super.key,
    required this.controller,
    required this.focus,
    this.editable,
    required this.variables,
    required this.multiline,
    required this.onChanged,
    this.child,
    this.editorBuilder,
    this.caretRect,
  }) : assert(child != null || editorBuilder != null);

  final TextEditingController controller;
  final FocusNode focus;
  final GlobalKey<EditableTextState>? editable;
  final Map<String, String> variables;
  final bool multiline;
  final VoidCallback? onChanged;
  final Widget? child;
  final Rect? Function()? caretRect;
  final Widget Function(BuildContext context, bool showingSuggestions)?
  editorBuilder;

  @override
  State<VariableSuggestions> createState() => _VariableSuggestionsState();
}

class _VariableSuggestionsState extends State<VariableSuggestions> {
  static final _prefix = RegExp(r'\{\{[ \t]*([\w.-]*)$');
  static final _suffix = RegExp(r'^[\w.-]*(?:[ \t]*\}\}?)?');
  static const _rowHeight = 32.0;

  final _portal = OverlayPortalController();
  final _scroll = ScrollController();
  TextEditingValue? _dismissed;
  String? _query;
  int _selected = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  RegExpMatch? _match(TextEditingValue value) {
    final caret = value.selection.baseOffset;
    if (!widget.focus.hasFocus ||
        value == _dismissed ||
        !value.selection.isCollapsed ||
        caret < 0 ||
        caret > value.text.length ||
        (value.isComposingRangeValid && !value.composing.isCollapsed)) {
      return null;
    }
    return _prefix.firstMatch(value.text.substring(0, caret));
  }

  void _insert(RegExpMatch match, String name) {
    final value = widget.controller.value;
    final end = value.selection.baseOffset;
    final suffix = _suffix.firstMatch(value.text.substring(end))!;
    final reference = '{{$name}}';
    widget.controller.value = TextEditingValue(
      text: value.text.replaceRange(match.start, end + suffix.end, reference),
      selection: TextSelection.collapsed(
        offset: match.start + reference.length,
      ),
    );
    widget.onChanged?.call();
  }

  void _move(int step, int count) {
    setState(() => _selected = (_selected + step) % count);
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final top = _selected * _rowHeight;
    final bottom = top + _rowHeight;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (bottom > position.pixels + position.viewportDimension) {
      _scroll.jumpTo(
        math.min(bottom - position.viewportDimension, position.maxScrollExtent),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.controller, widget.focus]),
    child: widget.child,
    builder: (context, child) {
      final value = widget.controller.value;
      final match = widget.variables.isEmpty ? null : _match(value);
      final query = match?.group(1)?.toLowerCase();
      final options = query == null
          ? const <MapEntry<String, String>>[]
          : widget.variables.entries
                .where((entry) => entry.key.toLowerCase().startsWith(query))
                .toList();
      if (_query != query || _selected >= options.length) {
        _query = query;
        _selected = 0;
      }
      if (_portal.isShowing != options.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (options.isNotEmpty) {
            _portal.show();
          } else {
            _portal.hide();
          }
        });
      }
      return OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: (overlayContext, layout) =>
            match == null || options.isEmpty
            ? const SizedBox.shrink()
            : _menu(overlayContext, layout, match, options),
        child: CallbackShortcuts(
          bindings: {
            if (match != null && options.isNotEmpty) ...{
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1, options.length),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1, options.length),
              const SingleActivator(LogicalKeyboardKey.enter): () =>
                  _insert(match, options[_selected].key),
              const SingleActivator(LogicalKeyboardKey.tab): () =>
                  _insert(match, options[_selected].key),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  setState(() => _dismissed = value),
            },
          },
          child: child ?? widget.editorBuilder!(context, options.isNotEmpty),
        ),
      );
    },
  );

  Widget _menu(
    BuildContext context,
    OverlayChildLayoutInfo layout,
    RegExpMatch match,
    List<MapEntry<String, String>> options,
  ) {
    final origin = MatrixUtils.transformPoint(
      layout.childPaintTransform,
      Offset.zero,
    );
    final overlay = layout.overlaySize;
    final width = math.min(380.0, overlay.width);
    var anchor = Rect.fromLTWH(
      origin.dx,
      origin.dy,
      layout.childSize.width,
      layout.childSize.height,
    );
    if (widget.editorBuilder != null) {
      anchor = Rect.fromLTWH(origin.dx + 12, origin.dy + 12, 0, 16);
    }
    final editable = widget.editable?.currentState;
    Rect? caret = widget.caretRect?.call();
    if (widget.multiline && editable != null) {
      final render = editable.renderEditable;
      caret = render
          .getLocalRectForCaret(widget.controller.selection.extent)
          .shift(render.localToGlobal(Offset.zero));
    }
    if (caret != null) {
      final fieldOrigin = (this.context.findRenderObject()! as RenderBox)
          .localToGlobal(Offset.zero);
      anchor = caret.shift(origin - fieldOrigin);
    }
    final desiredHeight = math.min(options.length, 6) * _rowHeight + 2;
    final below = math.max(0.0, overlay.height - anchor.bottom - 4);
    final above = math.max(0.0, anchor.top - 4);
    final opensAbove = below < desiredHeight && above > below;
    final height = math.min(desiredHeight, opensAbove ? above : below);
    final left = anchor.left.clamp(0.0, overlay.width - width);
    final top = opensAbove ? anchor.top - height - 4 : anchor.bottom + 4;
    final menu = TextFieldTapRegion(
      child: ExcludeFocus(
        child: Container(
          padding: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: VexTheme.paper,
            border: Border.all(color: VexTheme.line),
            borderRadius: BorderRadius.circular(VexTheme.controlRadius),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ListView.builder(
            controller: _scroll,
            primary: false,
            padding: EdgeInsets.zero,
            itemExtent: _rowHeight,
            itemCount: options.length,
            itemBuilder: (_, index) {
              final option = options[index];
              return VexButton(
                label: '${option.key}, ${option.value}',
                selected: index == _selected,
                onPress: () => _insert(match, option.key),
                child: Row(
                  children: [
                    Expanded(child: Text(option.key)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        option.value,
                        textAlign: TextAlign.right,
                        style: VexTheme.text(
                          code: true,
                          size: 12,
                          color: VexTheme.subtle,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: widget.editorBuilder == null
          ? menu
          : CodeEditorTapRegion(child: menu),
    );
  }
}
