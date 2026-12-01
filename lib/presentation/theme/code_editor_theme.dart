import 'package:flutter/widgets.dart';

import 'vex_theme.dart';

abstract final class CodeEditorTheme {
  static const fontSize = 13.0;
  static const lineHeight = 1.45;

  static const _keyColor = Color(0xFF123F81);
  static const key = TextStyle(color: _keyColor, fontWeight: FontWeight.w600);
  static const keyword = TextStyle(
    color: Color(0xFF72249B),
    fontWeight: FontWeight.w600,
  );
  static const string = TextStyle(color: Color(0xFF9C263D));
  static const number = TextStyle(color: Color(0xFF006157));
  static const literal = TextStyle(color: Color(0xFF6F2A82));
  static const comment = TextStyle(
    color: Color(0xFF4A5E73),
    fontStyle: FontStyle.italic,
  );
  static const builtIn = TextStyle(color: Color(0xFF07566E));
  static const function = TextStyle(color: Color(0xFF703B09));
  static const _variableColor = Color(0xFF7F3C0A);
  static const variable = TextStyle(color: _variableColor);
  static const environmentVariable = TextStyle(
    color: _variableColor,
    fontStyle: FontStyle.italic,
  );
  static const placeholder = TextStyle(
    color: _variableColor,
    backgroundColor: Color(0xFFFFF1D8),
    fontWeight: FontWeight.w600,
  );
  static final environmentPlaceholder = placeholder.copyWith(
    fontStyle: FontStyle.italic,
  );
  static const _punctuation = TextStyle(color: Color(0xFF46566D));

  static const json = {
    'attr': key,
    'string': string,
    'literal': literal,
    'number': number,
    'comment': comment,
    'punctuation': _punctuation,
  };

  static const javascript = {
    ...json,
    'keyword': keyword,
    'built_in': builtIn,
    'variable': builtIn,
    'property': TextStyle(color: _keyColor),
    'title': function,
    'regexp': literal,
    'subst': TextStyle(color: VexTheme.ink),
    'operator': _punctuation,
  };
}
