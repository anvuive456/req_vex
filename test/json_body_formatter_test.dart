import 'package:flutter_test/flutter_test.dart';
import 'package:req_vex/presentation/controls/json_body_formatter.dart';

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
  test('formats JSON drafts while preserving line and block comments', () {
    const draft =
        '{"url":"https://example.test", // next\n /* note */"ok":true}';
    final formatted = JsonBodyFormatter.format(draft);
    expect(formatted, contains('// next\n'));
    expect(formatted, contains('/* note */'));
    expect(JsonBodyFormatter.syntaxError(formatted!), isNull);
    final error = JsonBodyFormatter.syntaxError('{\n  /* missing close');
    expect(error?.message, 'Unterminated block comment');
    expect(error?.offset, 4);
  });
}
