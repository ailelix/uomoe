import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/onboarding/disclaimer_text.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';

void main() {
  group('disclaimerText', () {
    final en = disclaimerText(const Locale('en'));
    final zh = disclaimerText(const Locale('zh'));

    test('picks the language by locale, falling back to English', () {
      expect(en, startsWith('uomoe is an independent, unofficial application'));
      expect(zh, startsWith('uomoe 是一个独立的非官方应用'));

      expect(disclaimerText(const Locale('en', 'GB')), en);
      expect(disclaimerText(const Locale('zh', 'CN')), zh);
      expect(disclaimerText(const Locale('zh', 'TW')), zh);
      expect(
        disclaimerText(
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        ),
        zh,
      );
      expect(disclaimerText(const Locale('fr')), en);
      expect(disclaimerText(const Locale('ja')), en);
    });

    test('paragraphs are well-formed and match between languages', () {
      // DisclaimerPage splits on blank lines; stray whitespace would render
      // as empty or indented paragraphs.
      for (final text in [en, zh]) {
        expect(text, text.trim());
        final paragraphs = text.split('\n\n');
        for (final paragraph in paragraphs) {
          expect(paragraph.trim(), isNotEmpty);
          expect(paragraph, paragraph.trim());
        }
      }
      expect(zh.split('\n\n'), hasLength(en.split('\n\n').length));
    });
  });

  group('optionalFeatures', () {
    test('registry contains Resource Booker', () {
      final ids = optionalFeatures.map((feature) => feature.id);
      expect(ids, contains(kResourceBookerFeatureId));
      expect(ids.toSet().length, ids.length);
    });
  });
}
