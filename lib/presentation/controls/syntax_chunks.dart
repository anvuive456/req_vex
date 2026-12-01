import 'package:re_editor/re_editor.dart';

import '../../third_party/lezer_javascript/parser.dart';
import 'json_body_formatter.dart';

class SyntaxChunks implements CodeChunkAnalyzer {
  const SyntaxChunks({required this.javascript});

  final bool javascript;

  static const _closers = {'{': '}', '[': ']', '(': ')'};

  @override
  List<CodeChunk> run(CodeLines lines) {
    final source = lines.asString(TextLineBreak.lf, false);
    final breaks = '\n'.allMatches(source).iterator;
    var hasBreak = breaks.moveNext();
    var line = 0;
    final stack = <(String, int)>[];
    final chunks = <int, CodeChunk>{};
    final tokens = javascript ? _javascriptTokens(source) : _jsonTokens(source);
    for (final (token, offset) in tokens) {
      while (hasBreak && breaks.current.start < offset) {
        line++;
        hasBreak = breaks.moveNext();
      }
      final closer = _closers[token];
      if (closer != null) {
        stack.add((closer, line));
        continue;
      }
      if (stack.isEmpty || stack.last.$1 != token) continue;
      final (_, start) = stack.removeLast();
      // An adjacent opening and closing line also identifies a folded chunk.
      if (line > start) chunks[start] = CodeChunk(start, line);
    }
    return chunks.values.toList()..sort((a, b) => a.index.compareTo(b.index));
  }

  Iterable<(String, int)> _javascriptTokens(String source) sync* {
    final cursor = jsParser.parse(source).cursor();
    do {
      if (cursor.to - cursor.from == 1 && _isDelimiter(cursor.name)) {
        yield (cursor.name, cursor.from);
      }
    } while (cursor.next());
  }

  Iterable<(String, int)> _jsonTokens(String source) sync* {
    for (final match in JsonBodyFormatter.tokens(source)) {
      final token = match[0]!;
      if (_isDelimiter(token)) yield (token, match.start);
    }
  }

  bool _isDelimiter(String token) =>
      _closers.containsKey(token) || _closers.containsValue(token);
}
