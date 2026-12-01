import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/html/style_filter.dart';

void main() {
  group('filteredInlineStyles', () {
    test('removes blocked color, background, and font properties case-insensitively', () {
      final input = {
        'Color': '#000000',
        'BACKGROUND-color': 'white',
        'background': 'rgb(255, 255, 255)',
        'font-family': 'Times New Roman, serif',
        'font-size': '12pt',
        'font-weight': 'bold',
        'text-decoration': 'underline',
      };

      expect(
        filteredInlineStyles(input),
        {
          'font-weight': 'bold',
          'text-decoration': 'underline',
        },
      );
    });

    test('keeps formatting properties like font-style, text-align, and margins', () {
      final input = {
        'font-style': 'italic',
        'text-decoration-line': 'line-through',
        'text-align': 'center',
        'margin-left': '16px',
      };

      expect(filteredInlineStyles(input), input);
    });

    test('returns an empty map for empty input and does not mutate input', () {
      final input = {'color': 'red'};
      final result = filteredInlineStyles(input);
      expect(result, isEmpty);
      expect(input, {'color': 'red'});
      expect(filteredInlineStyles(const {}), isEmpty);
    });
  });

  group('parseInlineStyleAttribute', () {
    test('parses declarations with whitespace and colons inside values', () {
      expect(
        parseInlineStyleAttribute(
          ' Color : #111 ; font-weight: bold; background-image: url(https://example.com/a.png); ',
        ),
        {
          'Color': '#111',
          'font-weight': 'bold',
          'background-image': 'url(https://example.com/a.png)',
        },
      );
    });
  });
}
