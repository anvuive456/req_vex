part of 'code_text_field.dart';

class _InputLineNumbers extends CustomPainter {
  _InputLineNumbers(
    this.editableKey,
    ScrollController scroll,
    this.starts,
    this.style,
    this.scaler,
  ) : super(repaint: scroll);

  final GlobalKey<EditableTextState> editableKey;
  final List<int> starts;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final editor = editableKey.currentState?.renderEditable;
    if (editor == null || !editor.hasSize) return;
    final firstVisible = editor
        .getPositionForPoint(editor.localToGlobal(Offset.zero))
        .offset;
    var low = 0;
    var high = starts.length;
    while (low + 1 < high) {
      final mid = (low + high) ~/ 2;
      if (starts[mid] <= firstVisible) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    for (var line = low; line < starts.length; line++) {
      final caret = editor.getLocalRectForCaret(
        TextPosition(offset: starts[line]),
      );
      if (caret.top >= size.height) break;
      label.text = TextSpan(
        text: '${line + 1}',
        style: style.copyWith(color: VexTheme.subtle),
      );
      label.layout();
      label.paint(
        canvas,
        Offset(
          size.width - label.width - 8,
          caret.center.dy - label.height / 2,
        ),
      );
    }
    label.dispose();
  }

  @override
  bool shouldRepaint(_InputLineNumbers old) =>
      starts != old.starts || style != old.style || scaler != old.scaler;
}
