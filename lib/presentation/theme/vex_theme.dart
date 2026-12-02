import 'dart:io';

import 'package:flutter/widgets.dart';

abstract final class VexTheme {
  static const double iconSize = 16;
  static const double controlRadius = 8;
  static const double tableCellHorizontalPadding = 12;

  static const shell = Color(0xFF252D37);
  static const shellBorder = Color(0xFF404B59);
  static const shellText = Color(0xFFF4F6FA);
  static const shellMuted = Color(0xFFB9C6D7);
  static const rail = Color(0xFFEDF0F3);
  static const canvas = Color(0xFFF7F8FA);
  static const paper = Color(0xFFFFFFFF);
  static const line = Color(0xFFD4DAE2);
  static const ink = Color(0xFF202833);
  static const subtle = Color(0xFF52606D);
  static const accent = Color(0xFF2C519B);
  static const accentHover = Color(0xFF244687);
  static const accentPressed = Color(0xFF1D3971);
  static const active = Color(0xFFE5ECF9);
  static const success = Color(0xFF24674F);
  static const error = Color(0xFF9C3D32);
  static const warning = Color(0xFF81520E);

  /// Semantic color for an HTTP status code.
  static Color httpStatus(int status) => switch (status) {
    >= 400 => error,
    >= 300 => warning,
    >= 200 => success,
    _ => subtle,
  };

  static String get sans => Platform.isWindows ? 'Segoe UI' : 'Helvetica Neue';
  static String get mono => Platform.isWindows ? 'Consolas' : 'Menlo';

  static TextStyle text({
    double size = 13,
    Color color = ink,
    FontWeight weight = FontWeight.w400,
    bool code = false,
  }) => TextStyle(
    fontFamily: code ? mono : sans,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.35,
    fontFeatures: code ? const [FontFeature.tabularFigures()] : null,
  );
}
