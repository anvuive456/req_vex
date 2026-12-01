abstract final class JsonRequestBody {
  static const stringAndCommentPattern =
      r'"(?:\\[^\r\n]|[^"\\\r\n])*(?:"|\\?(?=\r|\n|$))|'
      r'//[^\r\n]*|/\*[\s\S]*?(?:\*/|$)';

  static final _stringsAndComments = RegExp(stringAndCommentPattern);
  static final _nonLineBreak = RegExp(r'[^\r\n]');

  static bool isComment(String token) =>
      token.startsWith('//') || token.startsWith('/*');

  static String withoutComments(String source) {
    var stripped = false;
    final body = source.replaceAllMapped(_stringsAndComments, (match) {
      final token = match[0]!;
      if (!isComment(token)) return token;
      if (token.startsWith('/*') &&
          (token.length < 4 || !token.endsWith('*/'))) {
        throw FormatException(
          'Unterminated block comment',
          source,
          match.start,
        );
      }
      stripped = true;
      return token.replaceAll(_nonLineBreak, ' ');
    });
    return stripped && body.trim().isEmpty ? '' : body;
  }
}
