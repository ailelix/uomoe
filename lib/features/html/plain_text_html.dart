final RegExp _blankLineSeparator = RegExp(r'\n[ \t]*\n+');

/// Converts plain user-entered text into safe HTML paragraphs for Canvas
/// discussions and replies (spec §6.5.3).
///
/// Escapes `&`, `<`, `>`, `"`, and `'`, splits on blank lines into `<p>…</p>`,
/// and converts single newlines within a paragraph into `<br>`.
String plainTextToHtml(String text) {
  final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (normalized.trim().isEmpty) {
    return '';
  }

  final escaped = _escapeHtml(normalized);
  final paragraphs = escaped
      .split(_blankLineSeparator)
      .where((paragraph) => paragraph.trim().isNotEmpty);

  final buffer = StringBuffer();
  for (final paragraph in paragraphs) {
    buffer
      ..write('<p>')
      ..write(paragraph.replaceAll('\n', '<br>'))
      ..write('</p>');
  }
  return buffer.toString();
}

String _escapeHtml(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final char = input[i];
    switch (char) {
      case '&':
        buffer.write('&amp;');
      case '<':
        buffer.write('&lt;');
      case '>':
        buffer.write('&gt;');
      case '"':
        buffer.write('&quot;');
      case "'":
        buffer.write('&#39;');
      default:
        buffer.write(char);
    }
  }
  return buffer.toString();
}
