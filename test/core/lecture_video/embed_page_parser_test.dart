import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

String _fixture(String name) =>
    File('test/fixtures/lecture_video/$name').readAsStringSync();

void main() {
  const id = '00000000-097c-a479-0000-01a1103a0400';

  group('parseEmbedPage', () {
    test('parses title, addedAt and captionsUrl from full fixture', () {
      final info = parseEmbedPage(_fixture('embedded_full.html'), id);

      expect(info.videoId, id);
      expect(info.title, 'COMP22111 - 06-Oct');
      expect(info.addedAt, DateTime(2026, 10, 6, 9));
      expect(
        info.captionsUrl?.host,
        'distribution.prod.media.its.manchester.ac.uk',
      );
      expect(info.captionsUrl?.path, endsWith('.vtt'));
    });

    test('returns null captionsUrl when captions is empty', () {
      final info = parseEmbedPage(_fixture('embedded_no_captions.html'), id);

      expect(info.title, 'COMP22111 - 06-Oct');
      expect(info.captionsUrl, isNull);
    });

    test('returns empty title when .video-information is missing', () {
      final info = parseEmbedPage(_fixture('embedded_no_title.html'), id);

      expect(info.title, '');
      expect(info.addedAt, isNull);
    });

    test('returns null addedAt when date cannot be parsed', () {
      final info = parseEmbedPage(_fixture('embedded_bad_date.html'), id);

      expect(info.title, 'COMP22111 - 06-Oct');
      expect(info.addedAt, isNull);
    });
  });
}
