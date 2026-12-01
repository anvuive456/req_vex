import 'dart:convert';

import 'package:flutter/services.dart';

import '../../application/collection_request_context.dart';

class JsonBodyFormatter extends TextInputFormatter {
  const JsonBodyFormatter();

  static final _tokens = RegExp(
    r'"(?:\\.|[^"\\])*"|'
    '${CollectionRequestContext.placeholder.pattern}|'
    r'[^\s{}\[\],:"]+|[^\s]',
  );

  static String? format(String source) {
    final tokens = _tokens
        .allMatches(source)
        .map((match) => match[0]!)
        .toList();
    try {
      // Validate the draft without resolving variables or re-encoding its values.
      jsonDecode(
        source.replaceAllMapped(_tokens, (match) {
          final token = match[0]!;
          return token.startsWith('{{') ? '"variable"' : token;
        }),
      );
    } on FormatException {
      return null;
    }
    final output = StringBuffer();
    var depth = 0;
    var previous = '';
    void newLine() => output.write('\n${'  ' * depth}');
    for (final token in tokens) {
      if (token == '}' || token == ']') {
        depth--;
        if (previous != '{' && previous != '[') newLine();
      } else if (previous == '{' || previous == '[' || previous == ',') {
        newLine();
      }
      output.write(token);
      if (token == ':') output.write(' ');
      if (token == '{' || token == '[') depth++;
      previous = token;
    }
    return output.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final replacedAll =
        oldValue.text.isEmpty ||
        (oldValue.selection.start == 0 &&
            oldValue.selection.end == oldValue.text.length);
    if (!replacedAll ||
        !newValue.composing.isCollapsed ||
        newValue.text.length < 2) {
      return newValue;
    }
    final formatted = format(newValue.text);
    if (formatted == null || formatted == newValue.text) return newValue;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
