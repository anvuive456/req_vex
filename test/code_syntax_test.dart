import 'package:req_vex/presentation/controls/json_body_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/presentation/controls/code_syntax.dart';
import 'package:req_vex/presentation/theme/vex_theme.dart';

void main() {
  test(
    'formats complete JSON pastes without changing tokens or incomplete drafts',
    () {
      const draft = '{"id":{{item.id}},"id":1e2,"name":"a,b","items":[]}';
      final pasted = const JsonBodyFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: draft),
      );
      expect(
        pasted.text,
        '{\n  "id": {{item.id}},\n  "id": 1e2,\n  "name": "a,b",\n  "items": []\n}',
      );
      expect(JsonBodyFormatter.format('{"id":'), isNull);
    },
  );

  test('JSON keys use a distinct color from each value type', () {
    final parts = CodeSyntax.highlight(
      '{"key":"text","n":1,"b":true,"v":null}',
      CodeLanguage.json,
    ).children!;
    final key = parts.firstWhere((part) => part.toPlainText() == '"key"');
    for (final token in ['"text"', '1', 'true', 'null']) {
      expect(
        parts.firstWhere((part) => part.toPlainText() == token).style?.color,
        isNot(key.style?.color),
      );
    }
  });

  test('highlights JavaScript while preserving an unfinished script', () {
    const source = "const value = 'unfinished\n// pending";
    final span = CodeSyntax.highlight(source, CodeLanguage.javascript);
    expect(span.toPlainText(), source);
    expect(span.children!.first.style?.color, VexTheme.accent);
    expect(span.children!.last.style?.color, VexTheme.subtle);
  });

  test('highlights variables inside JSON strings and as bare values', () {
    const source = '{"message":"Hi {{name}}", "id":{{id}}}';
    final span = CodeSyntax.highlight(
      source,
      CodeLanguage.json,
      variables: true,
    );
    expect(span.toPlainText(), source);
    for (final variable in ['{{name}}', '{{id}}']) {
      expect(
        span.children!
            .singleWhere((item) => item.toPlainText() == variable)
            .style
            ?.color,
        VexTheme.accent,
      );
    }
  });
}
