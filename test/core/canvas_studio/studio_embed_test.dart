import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  const mediaId = '5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107';

  group('studioEmbedOf', () {
    test('recognises Canvas external_tools/retrieve URL with encoded Studio launch URL', () {
      final uri = Uri.parse(
        'https://canvas.manchester.ac.uk/courses/86631/external_tools/retrieve?display=borderless&url=https%3A%2F%2Fuom.instructuremedia.com%2Flti%2Flaunch%3Fcustom_arc_launch_type%3Dbare_embed%26custom_arc_media_id%3D5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107%26custom_arc_start_at%3D0',
      );

      final embed = studioEmbedOf(uri);
      expect(embed, isNotNull);
      expect(embed!.courseId, 86631);
      expect(embed.mediaId, mediaId);
      expect(embed.startAt, Duration.zero);
    });

    test('recognises decoded Studio launch URL directly with null courseId', () {
      final uri = Uri.parse(
        'https://uom.instructuremedia.com/lti/launch?custom_arc_launch_type=bare_embed&custom_arc_media_id=$mediaId&custom_arc_start_at=0',
      );

      final embed = studioEmbedOf(uri);
      expect(embed, isNotNull);
      expect(embed!.courseId, isNull);
      expect(embed.mediaId, mediaId);
      expect(embed.startAt, Duration.zero);
    });

    test('parses custom_arc_start_at in seconds', () {
      final uri = Uri.parse(
        'https://uom.instructuremedia.com/lti/launch?custom_arc_media_id=$mediaId&custom_arc_start_at=95',
      );

      final embed = studioEmbedOf(uri);
      expect(embed, isNotNull);
      expect(embed!.startAt, const Duration(seconds: 95));
    });

    test('returns null when custom_arc_media_id is missing or empty', () {
      expect(
        studioEmbedOf(
          Uri.parse('https://uom.instructuremedia.com/lti/launch?custom_arc_start_at=10'),
        ),
        isNull,
      );
      expect(
        studioEmbedOf(
          Uri.parse('https://uom.instructuremedia.com/lti/launch?custom_arc_media_id='),
        ),
        isNull,
      );
    });

    test('rejects non-Studio hosts, non-Studio retrieve targets, and lecture videos', () {
      expect(
        studioEmbedOf(
          Uri.parse('https://evil.com/lti/launch?custom_arc_media_id=x'),
        ),
        isNull,
      );
      expect(
        studioEmbedOf(
          Uri.parse('https://evilinstructuremedia.com/lti/launch?custom_arc_media_id=x'),
        ),
        isNull,
      );
      expect(
        studioEmbedOf(
          Uri.parse(
            'https://canvas.manchester.ac.uk/courses/86631/external_tools/retrieve?url=https%3A%2F%2Fexample.com%2Ftool',
          ),
        ),
        isNull,
      );
      expect(
        studioEmbedOf(
          Uri.parse(
            'https://video.manchester.ac.uk/embedded/00000000-097c-a479-0000-01a1103a0400',
          ),
        ),
        isNull,
      );
    });
  });
}
