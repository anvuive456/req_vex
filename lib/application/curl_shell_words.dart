import 'dart:convert';

// Tokenizes the literal Bash syntax used by browser “Copy as cURL” commands.
List<String> curlShellWords(String source) {
  if (source.contains('\x00')) {
    throw const FormatException(
      'A cURL argument cannot contain a NUL character.',
    );
  }
  final words = <String>[];
  final ansiBytes = <int>[];
  final word = StringBuffer();
  var started = false;
  var quote = '';
  const escapes = {
    'a': '\x07',
    'b': '\b',
    'e': '\x1b',
    'E': '\x1b',
    'f': '\f',
    'n': '\n',
    'r': '\r',
    't': '\t',
    'v': '\x0b',
    '\\': '\\',
    "'": "'",
    '"': '"',
    '?': '?',
  };
  void flushAnsiBytes() {
    if (ansiBytes.isEmpty) return;
    word.write(utf8.decode(ansiBytes));
    ansiBytes.clear();
  }

  void addWord() {
    if (!started) return;
    words.add(word.toString());
    word.clear();
    started = false;
  }

  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (quote.isEmpty) {
      if (char == ' ' || char == '\t') {
        addWord();
        continue;
      }
      if ('\r\n;|&<>()`'.contains(char)) {
        throw const FormatException(
          'Paste one cURL command with literal arguments.',
        );
      }
      if (char == "'" || char == '"') {
        quote = char;
        started = true;
        continue;
      }
      if (char == '\$' && i + 1 < source.length && source[i + 1] == "'") {
        quote = 'ansi';
        started = true;
        i++;
        continue;
      }
    } else if (char == quote || (quote == 'ansi' && char == "'")) {
      flushAnsiBytes();
      quote = '';
      continue;
    }

    if (char == '\\' && quote != "'") {
      if (++i >= source.length) {
        throw const FormatException(
          'The cURL command ends with an incomplete escape.',
        );
      }
      final next = source[i];
      if (next == '\r' && i + 1 < source.length && source[i + 1] == '\n') {
        i++;
        continue;
      }
      if (next == '\n') continue;
      started = true;
      if (quote == 'ansi') {
        if (escapes[next] case final String value) {
          flushAnsiBytes();
          word.write(value);
        } else if ('xuU01234567'.contains(next)) {
          final octal = '01234567'.contains(next);
          final radix = octal ? 8 : 16;
          final length = switch (next) {
            'u' => 4,
            'U' => 8,
            'x' => 2,
            _ => 3,
          };
          final start = octal ? i : i + 1;
          var end = start;
          while (end < source.length &&
              end - start < length &&
              int.tryParse(source[end], radix: radix) != null) {
            end++;
          }
          final code = int.tryParse(source.substring(start, end), radix: radix);
          if (code == null ||
              code == 0 ||
              code > 0x10ffff ||
              ((octal || next == 'x') && code > 0xff)) {
            throw const FormatException(
              'The cURL command contains a binary or invalid shell escape.',
            );
          }
          if (octal || next == 'x') {
            ansiBytes.add(code);
          } else {
            flushAnsiBytes();
            word.writeCharCode(code);
          }
          i = end - 1;
        } else {
          flushAnsiBytes();
          word.write('\\$next');
        }
      } else {
        if (quote == '"' && !r'\$"`\\'.contains(next)) word.write('\\');
        word.write(next);
      }
      continue;
    }

    if ((quote.isEmpty || quote == '"') && (char == '\$' || char == '`')) {
      throw const FormatException(
        'Shell variables and substitutions are not supported.',
      );
    }
    started = true;
    flushAnsiBytes();
    word.write(char);
  }
  if (quote.isNotEmpty) {
    throw const FormatException('Close the quoted cURL argument.');
  }
  addWord();
  return words;
}

String quoteCurlWord(String value) {
  if (value.contains('\x00')) {
    throw const FormatException(
      'A cURL argument cannot contain a NUL character.',
    );
  }
  return "'${value.replaceAll("'", "'\\''")}'";
}
