import 'package:flutter/widgets.dart';

import '../../application/collection_request_context.dart';
import '../controls/code_syntax.dart';
import '../theme/vex_theme.dart';

class RequestTextController extends TextEditingController {
  RequestTextController(String text, {this._language}) : super(text: text);

  CodeLanguage? _language;
  set language(CodeLanguage? next) {
    if (_language == next) return;
    _language = next;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: true,
      );
    }
    final syntax = _language;
    if (syntax != null) {
      return CodeSyntax.highlight(
        text,
        syntax,
        style: style,
        variables: syntax == CodeLanguage.json,
      );
    }
    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in CollectionRequestContext.placeholder.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(offset, match.start)));
      spans.add(
        TextSpan(
          text: match[0],
          style: const TextStyle(color: VexTheme.accent),
        ),
      );
      offset = match.end;
    }
    spans.add(TextSpan(text: text.substring(offset)));
    return TextSpan(style: style, children: spans);
  }
}
