import 'dart:convert';

import 'package:flutter/services.dart';

import '../../application/collection_request_context.dart';
import '../../application/json_request_body.dart';

class JsonBodyFormatter extends TextInputFormatter {
  const JsonBodyFormatter();

  static final _tokens = RegExp(
    '${JsonRequestBody.stringAndCommentPattern}|'
    '${CollectionRequestContext.placeholder.pattern}|'
    r'[^\s{}\[\],:"/]+|[^\s]',
  );

  static Iterable<RegExpMatch> tokens(String source) =>
      _tokens.allMatches(source);

  static final _nonLineBreak = RegExp(r'[^\r\n]');

  static FormatException? syntaxError(String source, {bool variables = true}) {
    try {
      final body = JsonRequestBody.withoutComments(source);
      if (body.isEmpty && source.isNotEmpty) return null;
      final draft = variables
          ? body.replaceAllMapped(_tokens, (match) {
              final token = match[0]!;
              if (!token.startsWith('{{')) return token;
              // Keep parser offsets aligned with the draft.
              return '""${token.substring(2).replaceAll(_nonLineBreak, ' ')}';
            })
          : body;
      jsonDecode(draft);
      return null;
    } on FormatException catch (error) {
      return error;
    }
  }

  static String? format(String source) {
    if (syntaxError(source) != null) return null;
    final output = StringBuffer();
    var depth = 0;
    var previous = '';
    var afterComment = false;
    void newLine() => output.write('\n${'  ' * depth}');
    for (final match in tokens(source)) {
      final token = match[0]!;
      if (JsonRequestBody.isComment(token)) {
        if (output.isNotEmpty) newLine();
        output.write(token);
        afterComment = true;
        continue;
      }
      if (token == '}' || token == ']') {
        depth--;
        if (afterComment || (previous != '{' && previous != '[')) newLine();
      } else if (afterComment ||
          previous == '{' ||
          previous == '[' ||
          previous == ',') {
        newLine();
      } else if (previous == ':') {
        output.write(' ');
      }
      output.write(token);
      if (token == '{' || token == '[') depth++;
      previous = token;
      afterComment = false;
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
