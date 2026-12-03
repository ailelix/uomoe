import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/html/canvas_link.dart';

void main() {
  group('linkTargetFor', () {
    group('Canvas native routes (spec §5.6)', () {
      test('maps course root URL', () {
        expect(
          linkTargetFor(Uri.parse('https://canvas.manchester.ac.uk/courses/42')),
          const AppRoute('/courses/42'),
        );
        expect(
          linkTargetFor(Uri.parse('https://canvas.manchester.ac.uk/courses/42/')),
          const AppRoute('/courses/42'),
        );
      });

      test('maps course page URLs', () {
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/pages/week-1'),
          ),
          const AppRoute('/courses/42/pages/week-1'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/pages'),
          ),
          const AppRoute('/courses/42/pages'),
        );
      });

      test('maps assignment URLs', () {
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/assignments/101'),
          ),
          const AppRoute('/courses/42/assignments/101'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/assignments'),
          ),
          const AppRoute('/courses/42/assignments'),
        );
      });

      test('maps discussion topic URLs', () {
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/42/discussion_topics/77',
            ),
          ),
          const AppRoute('/courses/42/discussions/77'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/42/discussion_topics',
            ),
          ),
          const AppRoute('/courses/42/discussions'),
        );
      });

      test('maps course announcements URL', () {
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/42/announcements',
            ),
          ),
          const AppRoute('/courses/42/announcements'),
        );
      });

      test('maps file URLs with optional download/preview and query params', () {
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/5/files/9'),
          ),
          const AppRoute('/files/9'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/5/files/9/download?verifier=x',
            ),
          ),
          const AppRoute('/files/9'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/5/files/9/preview?wrap=1',
            ),
          ),
          const AppRoute('/files/9'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/files/9/download?verifier=x',
            ),
          ),
          const AppRoute('/files/9'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/5/files'),
          ),
          const AppRoute('/courses/5/files'),
        );
      });

      test('maps modules, grades, and syllabus URLs', () {
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/modules'),
          ),
          const AppRoute('/courses/42/modules'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/grades'),
          ),
          const AppRoute('/courses/42/grades'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://canvas.manchester.ac.uk/courses/42/assignments/syllabus',
            ),
          ),
          const AppRoute('/courses/42/syllabus'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.manchester.ac.uk/courses/42/syllabus'),
          ),
          const AppRoute('/courses/42/syllabus'),
        );
      });

      test('resolves relative URLs against https://canvas.manchester.ac.uk/', () {
        expect(
          linkTargetFor(Uri.parse('/courses/1/pages/intro')),
          const AppRoute('/courses/1/pages/intro'),
        );
        expect(
          linkTargetFor(Uri.parse('/courses/5/files/9/download?verifier=x')),
          const AppRoute('/files/9'),
        );
        expect(
          linkTargetFor(Uri.parse('/courses/1/quizzes/3')),
          CanvasWeb(
            Uri.parse('https://canvas.manchester.ac.uk/courses/1/quizzes/3'),
          ),
        );
      });

      test('maps other Canvas URLs to CanvasWeb', () {
        final quizUrl = Uri.parse(
          'https://canvas.manchester.ac.uk/courses/42/quizzes/10',
        );
        expect(linkTargetFor(quizUrl), CanvasWeb(quizUrl));

        final calendarUrl = Uri.parse(
          'https://canvas.manchester.ac.uk/calendar',
        );
        expect(linkTargetFor(calendarUrl), CanvasWeb(calendarUrl));

        final folderUrl = Uri.parse(
          'https://canvas.manchester.ac.uk/courses/42/files/folder/Lectures',
        );
        expect(linkTargetFor(folderUrl), CanvasWeb(folderUrl));
      });

      test('matches Canvas host case-insensitively and supports custom host', () {
        expect(
          linkTargetFor(
            Uri.parse('https://CANVAS.MANCHESTER.AC.UK/courses/7/modules'),
          ),
          const AppRoute('/courses/7/modules'),
        );
        expect(
          linkTargetFor(
            Uri.parse('https://canvas.example.edu/courses/7/grades'),
            canvasHost: 'canvas.example.edu',
          ),
          const AppRoute('/courses/7/grades'),
        );
      });
    });

    group('External links', () {
      test('opens external http and https URLs in the in-app WebView', () {
        final httpsUrl = Uri.parse('https://example.com');
        expect(linkTargetFor(httpsUrl), InAppWeb(httpsUrl));

        final httpUrl = Uri.parse('http://example.org/doc?a=1');
        expect(linkTargetFor(httpUrl), InAppWeb(httpUrl));
      });

      test('opens mailto, tel and sms links with the system handler', () {
        for (final raw in [
          'mailto:student@manchester.ac.uk',
          'tel:+441612750000',
          'sms:+441612750000',
        ]) {
          final url = Uri.parse(raw);
          expect(linkTargetFor(url), ExternalBrowser(url), reason: raw);
        }
      });
    });

    group('Lecture video links', () {
      const videoId = '00000000-097c-a479-0000-01a1103a0400';

      test('maps embedded and weblounge-files URLs to /video/:videoId', () {
        expect(
          linkTargetFor(
            Uri.parse('https://video.manchester.ac.uk/embedded/$videoId'),
          ),
          const AppRoute('/courses/video/$videoId'),
        );
        expect(
          linkTargetFor(
            Uri.parse(
              'https://video.manchester.ac.uk/weblounge-files/$videoId',
            ),
          ),
          const AppRoute('/courses/video/$videoId'),
        );
      });

      test('routes videos into the requesting shell branch', () {
        expect(
          linkTargetFor(
            Uri.parse('https://video.manchester.ac.uk/embedded/$videoId'),
            videoBranchRoot: '/messages',
          ),
          const AppRoute('/messages/video/$videoId'),
        );
      });

      test('keeps lecture portal pages in the in-app WebView', () {
        final portalUrl = Uri.parse(
          'https://video.manchester.ac.uk/lectures/1e14164322202e41d38a13acbddc1be6/3b095faa-bdf9-4947-a2b6-944ef1d6c38a/',
        );
        expect(linkTargetFor(portalUrl), InAppWeb(portalUrl));
      });
    });

    group('Canvas Studio links', () {
      const mediaId = '5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107';

      test('maps Canvas Studio retrieve URL to /studio/:courseId/:mediaId', () {
        final retrieveUrl = Uri.parse(
          'https://canvas.manchester.ac.uk/courses/86631/external_tools/retrieve?display=borderless&url=https%3A%2F%2Fuom.instructuremedia.com%2Flti%2Flaunch%3Fcustom_arc_launch_type%3Dbare_embed%26custom_arc_media_id%3D5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107%26custom_arc_start_at%3D0',
        );
        expect(
          linkTargetFor(retrieveUrl),
          const AppRoute('/courses/studio/86631/$mediaId'),
        );

        final withStartAt = Uri.parse(
          'https://canvas.manchester.ac.uk/courses/86631/external_tools/retrieve?display=borderless&url=https%3A%2F%2Fuom.instructuremedia.com%2Flti%2Flaunch%3Fcustom_arc_media_id%3D$mediaId%26custom_arc_start_at%3D95',
        );
        expect(
          linkTargetFor(withStartAt),
          const AppRoute('/courses/studio/86631/$mediaId?t=95'),
        );
      });

      test('keeps non-Studio retrieve URLs in CanvasWeb', () {
        final otherRetrieve = Uri.parse(
          'https://canvas.manchester.ac.uk/courses/86631/external_tools/retrieve?display=borderless&url=https%3A%2F%2Fexample.com%2Ftool',
        );
        expect(linkTargetFor(otherRetrieve), CanvasWeb(otherRetrieve));
      });
    });

    group('Ignored / unsafe schemes (Review Focus 3)', () {
      test('ignores javascript: URLs', () {
        expect(
          linkTargetFor(Uri.parse('javascript:alert(1)')),
          const Ignored(),
        );
        expect(
          linkTargetFor(Uri.parse('JAVASCRIPT:void(0)')),
          const Ignored(),
        );
      });

      test('ignores data: URLs', () {
        expect(
          linkTargetFor(Uri.parse('data:text/html,x')),
          const Ignored(),
        );
        expect(
          linkTargetFor(Uri.parse('data:text/html,<script>alert(1)</script>')),
          const Ignored(),
        );
      });

      test('ignores file: and unknown schemes', () {
        expect(
          linkTargetFor(Uri.parse('file:///etc/passwd')),
          const Ignored(),
        );
        expect(
          linkTargetFor(Uri.parse('ftp://example.com/resource')),
          const Ignored(),
        );
        expect(
          linkTargetFor(Uri.parse('intent://scan/#Intent;end')),
          const Ignored(),
        );
        expect(
          linkTargetFor(Uri.parse('bitcoin:abc')),
          const Ignored(),
        );
      });

      test('ignores empty and pure fragment URIs', () {
        expect(linkTargetFor(Uri()), const Ignored());
        expect(linkTargetFor(Uri.parse('#section-1')), const Ignored());
      });
    });
  });
}
