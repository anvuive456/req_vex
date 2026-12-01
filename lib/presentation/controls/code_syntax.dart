import 'package:flutter/widgets.dart';

import '../../application/collection_request_context.dart';
import '../theme/vex_theme.dart';

enum CodeLanguage { javascript, json }

abstract final class CodeSyntax {
  static const _quoted = r'"(?:\\[^\r\n]|[^"\\\r\n])*(?:"|\\?(?=\r|\n|$))';
  static const _number = r'-?\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b';
  static final _json = RegExp(
    '(?<key>$_quoted)(?=\\s*:)|(?<string>$_quoted)|(?<literal>\\b(?:true|false|null)\\b)|$_number',
  );
  static final _requestJson = RegExp(
    '(?:${CollectionRequestContext.placeholder.pattern})|${_json.pattern}',
  );
  static final _javascript = RegExp(
    r'(?<comment>//[^\r\n]*|/\*[\s\S]*?(?:\*/|$))|'
    '(?<string>$_quoted|'
    r"'(?:\\.|[^'\\\r\n])*(?:'|\\?(?=\r|\n|$))|"
    r'`(?:\\[\s\S]|[^`\\])*(?:`|\\?$))|'
    r'(?<literal>\b(?:async|await|break|case|catch|class|const|continue|default|delete|do|else|export|extends|false|finally|for|from|function|if|import|in|instanceof|let|new|null|of|return|static|switch|this|throw|true|try|typeof|undefined|var|void|while|yield)\b)|'
    '$_number',
  );

  static TextSpan highlight(
    String text,
    CodeLanguage language, {
    TextStyle? style,
    bool variables = false,
  }) {
    final pattern = language == CodeLanguage.json
        ? (variables ? _requestJson : _json)
        : _javascript;
    final spans = <TextSpan>[];
    var offset = 0;
    void add(String segment, Color? color) {
      if (segment.isEmpty) return;
      final style = color == null ? null : TextStyle(color: color);
      if (!variables || !segment.contains('{{')) {
        spans.add(TextSpan(text: segment, style: style));
        return;
      }
      var start = 0;
      for (final variable in CollectionRequestContext.placeholder.allMatches(
        segment,
      )) {
        spans.add(
          TextSpan(
            text: segment.substring(start, variable.start),
            style: style,
          ),
        );
        spans.add(
          TextSpan(
            text: variable[0],
            style: const TextStyle(color: VexTheme.accent),
          ),
        );
        start = variable.end;
      }
      spans.add(TextSpan(text: segment.substring(start), style: style));
    }

    for (final match in pattern.allMatches(text)) {
      add(text.substring(offset, match.start), null);
      Color color;
      if (language == CodeLanguage.javascript &&
          match.namedGroup('comment') != null) {
        color = VexTheme.subtle;
      } else if (language == CodeLanguage.json &&
          match.namedGroup('key') != null) {
        color = VexTheme.accent;
      } else if (match.namedGroup('string') != null) {
        color = VexTheme.success;
      } else if (match.namedGroup('literal') != null) {
        color = language == CodeLanguage.json
            ? VexTheme.warning
            : VexTheme.accent;
      } else {
        color = VexTheme.warning;
      }
      add(match[0]!, color);
      offset = match.end;
    }
    add(text.substring(offset), null);
    return TextSpan(style: style, children: spans);
  }
}
