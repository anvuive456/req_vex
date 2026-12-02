import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/presentation/controls/syntax_diagnostic.dart';

void main() {
  test('checks JavaScript with modern expressions and literal delimiters', () {
    const source = r'''
const match = /[(){}]/.test(")");
const value = config?.items?.[0] ?? 42;
const label = `${value}: ${match}`;
''';
    expect(checkJavaScriptSyntax(source), isNull);

    final unexpected = checkJavaScriptSyntax(
      'const ok = true;\r\nlet value = ;',
    );
    expect(unexpected, isNotNull);
    expect(unexpected!.line, 2);

    final incomplete = checkJavaScriptSyntax('if (true) {\n  console.log(42);');
    expect(incomplete, isNotNull);
    expect(incomplete!.line, 2);
  });
  test('finds JavaScript variables and skips quoted and commented names', () {
    const source =
        'const count = 42;\r\nconsole.log(count, "ignored"); // skipped';
    final analysis = analyzeJavaScript(source);
    final names = [
      for (final line in analysis.variables.values)
        for (final range in line.ranges)
          line.text.substring(range.start, range.end),
    ];
    expect(analysis.diagnostic, isNull);
    expect(names, ['count', 'console', 'count']);
  });
  test('recognizes direct environment variable access in scripts', () {
    const source = 'variables.token; variables["api-key"]; other.token;';
    final line = analyzeJavaScript(source).variables.values.single;
    expect(
      line.ranges.map((range) => range.requestVariable).nonNulls.toList(),
      ['token', 'api-key'],
    );
  });
}
