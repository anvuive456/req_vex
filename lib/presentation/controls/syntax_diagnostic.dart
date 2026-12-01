import '../../third_party/lezer_javascript/parser.dart';

class SyntaxDiagnostic {
  const SyntaxDiagnostic(
    this.message, {
    required this.line,
    required this.column,
  });

  factory SyntaxDiagnostic.at(String source, int offset, String message) {
    final before = source.substring(0, offset.clamp(0, source.length));
    final lines = before.split(RegExp(r'\r\n|[\r\n]'));
    return SyntaxDiagnostic(
      message,
      line: lines.length,
      column: lines.last.length + 1,
    );
  }

  final String message;
  final int line;
  final int column;
}

typedef VariableRange = ({int start, int end, String? requestVariable});

typedef JavaScriptVariableLine = ({String text, List<VariableRange> ranges});

typedef JavaScriptAnalysis = ({
  SyntaxDiagnostic? diagnostic,
  Map<int, JavaScriptVariableLine> variables,
});

SyntaxDiagnostic? checkJavaScriptSyntax(String source) =>
    analyzeJavaScript(source).diagnostic;

JavaScriptAnalysis analyzeJavaScript(String source) {
  final cursor = jsParser.parse(source).cursor();
  final breaks = RegExp(r'\r\n|[\r\n]').allMatches(source).iterator;
  var hasBreak = breaks.moveNext();
  var line = 0;
  var lineStart = 0;
  SyntaxDiagnostic? diagnostic;
  final variables = <int, JavaScriptVariableLine>{};

  do {
    if (diagnostic == null && cursor.type.isError) {
      diagnostic = SyntaxDiagnostic.at(
        source,
        cursor.from,
        cursor.from == cursor.to
            ? 'Incomplete JavaScript syntax'
            : 'Unexpected JavaScript token',
      );
    }
    var start = cursor.from;
    var end = cursor.to;
    String? requestVariable;
    if (cursor.name != 'VariableDefinition' && cursor.name != 'VariableName') {
      final name = cursor.name;
      if (name != 'PropertyName' && name != 'String') continue;
      final parent = cursor.node.parent;
      final receiver = parent?.firstChild;
      if (parent?.name != 'MemberExpression' ||
          receiver?.name != 'VariableName' ||
          source.substring(receiver!.from, receiver.to) != 'variables') {
        continue;
      }
      if (name == 'String') {
        if (end - start < 2 || source[start] != source[end - 1]) continue;
        start++;
        end--;
      }
      requestVariable = source.substring(start, end);
    }
    while (hasBreak && breaks.current.start < start) {
      line++;
      lineStart = breaks.current.end;
      hasBreak = breaks.moveNext();
    }
    final lineEnd = hasBreak ? breaks.current.start : source.length;
    if (end > lineEnd || start == end) continue;
    final entry = variables.putIfAbsent(
      line,
      () => (text: source.substring(lineStart, lineEnd), ranges: []),
    );
    entry.ranges.add((
      start: start - lineStart,
      end: end - lineStart,
      requestVariable: requestVariable,
    ));
  } while (cursor.next());
  return (diagnostic: diagnostic, variables: variables);
}
