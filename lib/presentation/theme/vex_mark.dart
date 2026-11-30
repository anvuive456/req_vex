import 'package:flutter/widgets.dart';

class VexMark extends StatelessWidget {
  const VexMark({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.square(24), painter: _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final mark = Path()
      ..moveTo(3, 6)
      ..lineTo(8, 18)
      ..lineTo(13, 6)
      ..moveTo(13, 18)
      ..lineTo(21, 6);
    final pen = Paint()
      ..color = const Color(0xFF91D9BA)
      ..strokeWidth = 1.65
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(mark, pen);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
