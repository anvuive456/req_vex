import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/javascript.dart';

import '../theme/vex_theme.dart';
import 'vex_button.dart';

class ScriptSuggestions extends StatelessWidget {
  const ScriptSuggestions({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CodeAutocomplete(
    promptsBuilder: _JavaScriptPrompts(),
    viewBuilder: (context, notifier, onSelected) => PreferredSize(
      preferredSize: Size(180, notifier.value.prompts.length * 28.0 + 2),
      child: ExcludeFocus(
        child: Container(
          width: 180,
          decoration: BoxDecoration(
            color: VexTheme.paper,
            border: Border.all(color: VexTheme.line),
            borderRadius: BorderRadius.circular(VexTheme.controlRadius),
          ),
          child: ValueListenableBuilder(
            valueListenable: notifier,
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < value.prompts.length; index++)
                  VexButton(
                    label: value.prompts[index].word,
                    height: 28,
                    centerLabel: false,
                    selected: index == value.index,
                    onPress: () =>
                        onSelected(value.copyWith(index: index).autocomplete),
                    child: Text(
                      value.prompts[index].word,
                      style: VexTheme.text(code: true, size: 12),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
    child: child,
  );
}

class _JavaScriptPrompts extends CodeAutocompletePromptsBuilder {
  static final _builder = DefaultCodeAutocompletePromptsBuilder(
    language: langJavascript,
    directPrompts: const [
      CodeKeywordPrompt(word: 'afterResponse'),
      CodeKeywordPrompt(word: 'request'),
      CodeKeywordPrompt(word: 'variables'),
      CodeKeywordPrompt(word: 'console'),
    ],
    relatedPrompts: const {
      'request': [
        CodeKeywordPrompt(word: 'setHeader'),
        CodeKeywordPrompt(word: 'method'),
        CodeKeywordPrompt(word: 'url'),
        CodeKeywordPrompt(word: 'headers'),
        CodeKeywordPrompt(word: 'params'),
        CodeKeywordPrompt(word: 'body'),
      ],
      'response': [
        CodeKeywordPrompt(word: 'json'),
        CodeKeywordPrompt(word: 'status'),
        CodeKeywordPrompt(word: 'headers'),
        CodeKeywordPrompt(word: 'body'),
        CodeKeywordPrompt(word: 'truncated'),
      ],
      'console': [
        CodeKeywordPrompt(word: 'log'),
        CodeKeywordPrompt(word: 'info'),
        CodeKeywordPrompt(word: 'warn'),
        CodeKeywordPrompt(word: 'error'),
        CodeKeywordPrompt(word: 'debug'),
      ],
    },
  );

  @override
  CodeAutocompleteEditingValue? build(
    BuildContext context,
    CodeLine codeLine,
    CodeLineSelection selection,
  ) {
    final matches = _builder.build(context, codeLine, selection);
    return matches?.copyWith(prompts: matches.prompts.take(6).toList());
  }
}
