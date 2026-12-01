import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/html/plain_text_html.dart';

void main() {
  group('plainTextToHtml', () {
    test('escapes HTML special characters and splits paragraphs on blank lines', () {
      expect(plainTextToHtml('a<b\n\nc'), '<p>a&lt;b</p><p>c</p>');
    });

    test('converts single newlines within a paragraph to <br>', () {
      expect(plainTextToHtml('line 1\nline 2'), '<p>line 1<br>line 2</p>');
    });

    test('escapes ampersand, angle brackets, double and single quotes', () {
      expect(
        plainTextToHtml('a & b < c > d "e" \'f\''),
        '<p>a &amp; b &lt; c &gt; d &quot;e&quot; &#39;f&#39;</p>',
      );
    });

    test('normalizes CRLF and collapses multiple blank lines', () {
      expect(
        plainTextToHtml('first\r\nline\r\n\r\n\r\nsecond'),
        '<p>first<br>line</p><p>second</p>',
      );
      expect(
        plainTextToHtml('first\n   \nsecond'),
        '<p>first</p><p>second</p>',
      );
    });

    test('returns empty string for empty or whitespace-only text', () {
      expect(plainTextToHtml(''), '');
      expect(plainTextToHtml('   \n\n  '), '');
    });
  });
}
