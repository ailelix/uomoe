import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/video/video_source.dart';

void main() {
  const lectureId = '00000000-097c-a479-0000-01a1103a0400';
  const studioMediaId = '5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107';

  group('VideoSource', () {
    test('LectureSource produces expected keys, route, and startAt', () {
      const source = LectureSource(lectureId);

      expect(source.downloadKey, 'lecture-$lectureId');
      expect(source.progressKey, lectureId);
      expect(source.subRoute, 'video/$lectureId');
      expect(source.startAt, Duration.zero);
    });

    test('StudioSource produces expected keys and route with optional ?t=', () {
      const noStart = StudioSource(courseId: 86631, mediaId: 'abc-1');
      expect(noStart.downloadKey, 'studio-86631-abc-1');
      expect(noStart.progressKey, 'studio-86631-abc-1');
      expect(noStart.subRoute, 'studio/86631/abc-1');
      expect(noStart.startAt, Duration.zero);

      const withStart = StudioSource(
        courseId: 86631,
        mediaId: 'abc-1',
        startAt: Duration(seconds: 95),
      );
      expect(withStart.subRoute, 'studio/86631/abc-1?t=95');
    });

    test('CanvasMediaSource produces expected keys and route', () {
      const source = CanvasMediaSource(16599337);
      expect(source.downloadKey, 'canvasmedia-16599337');
      expect(source.progressKey, 'canvasmedia-16599337');
      expect(source.subRoute, 'media/16599337');
      expect(source.startAt, Duration.zero);
    });
  });

  group('sourceForDownloadKey', () {
    test('restores CanvasMediaSource from canvasmedia-<fileId>', () {
      expect(
        sourceForDownloadKey('canvasmedia-16599337'),
        const CanvasMediaSource(16599337),
      );
      expect(sourceForDownloadKey('canvasmedia-'), isNull);
      expect(sourceForDownloadKey('canvasmedia-abc'), isNull);
      expect(sourceForDownloadKey('canvasmedia-0'), isNull);
    });

    test('restores LectureSource from lecture-<id>', () {
      final source = sourceForDownloadKey('lecture-$lectureId');
      expect(source, const LectureSource(lectureId));
    });

    test('restores StudioSource preserving full hyphenated mediaId', () {
      final source = sourceForDownloadKey('studio-86631-$studioMediaId');
      expect(
        source,
        const StudioSource(courseId: 86631, mediaId: studioMediaId),
      );
    });

    test('returns null for malformed or unknown keys', () {
      expect(sourceForDownloadKey(''), isNull);
      expect(sourceForDownloadKey('garbage'), isNull);
      expect(sourceForDownloadKey('lecture-'), isNull);
      expect(sourceForDownloadKey('studio-notanint-abc'), isNull);
      expect(sourceForDownloadKey('studio-86631-'), isNull);
      expect(sourceForDownloadKey('studio-86631'), isNull);
    });
  });

  group('studioWebUrl', () {
    test('round-trips through studioEmbedOf to same courseId and mediaId', () {
      final url = studioWebUrl(86631, studioMediaId);
      final embed = studioEmbedOf(url);

      expect(embed, isNotNull);
      expect(embed!.courseId, 86631);
      expect(embed.mediaId, studioMediaId);
    });
  });
}
