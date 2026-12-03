import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_detail_page.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';

void main() {
  group('discussionNotFound', () {
    test('matches only a Canvas 404', () {
      expect(
        discussionNotFound(const ServerRejectedException(404, 'Not Found')),
        isTrue,
      );
      expect(
        discussionNotFound(const ServerRejectedException(403, 'Forbidden')),
        isFalse,
      );
      expect(
        discussionNotFound(const ServiceFailureException('upstream')),
        isFalse,
      );
      expect(discussionNotFound(null), isFalse);
    });
  });

  group('discussionWebUrl', () {
    test('adds embed=true and preserves existing query parameters', () {
      final url = discussionWebUrl(
        courseId: 86639,
        topicId: 839737,
        htmlUrl: Uri.parse(
          'https://canvas.manchester.ac.uk/courses/86639/discussion_topics/839737?foo=bar',
        ),
      );

      expect(url.host, 'canvas.manchester.ac.uk');
      expect(url.path, '/courses/86639/discussion_topics/839737');
      expect(url.queryParameters['foo'], 'bar');
      expect(url.queryParameters['embed'], 'true');
    });

    test('falls back to the standard course path', () {
      final url = discussionWebUrl(courseId: 7, topicId: 9);

      expect(url.path, '/courses/7/discussion_topics/9');
      expect(url.queryParameters['embed'], 'true');
    });

    test('does not add Canvas parameters to another host', () {
      final url = discussionWebUrl(
        courseId: 7,
        topicId: 9,
        htmlUrl: Uri.parse('https://example.com/discussions/9'),
      );

      expect(url.toString(), 'https://example.com/discussions/9');
    });
  });

  group('discussionRouteKey', () {
    test('parses course discussion routes only', () {
      expect(discussionRouteKey('/courses/42/discussions/77'), (
        courseId: 42,
        topicId: 77,
      ));
      expect(discussionRouteKey('/courses/42/pages/intro'), isNull);
      expect(discussionRouteKey('/courses/42/discussions/new'), isNull);
    });
  });

  group('DiscussionTopic.fromJson', () {
    test('parses the Canvas anonymous state', () {
      final topic = DiscussionTopic.fromJson({
        'id': 839737,
        'title': 'Assignment 1 Discussion',
        'anonymous_state': 'partial_anonymity',
        'html_url': 'https://canvas.manchester.ac.uk/courses/86639/discussion_topics/839737',
      });

      expect(topic.anonymousState, 'partial_anonymity');
    });

    test('leaves the anonymous state null for ordinary topics', () {
      final topic = DiscussionTopic.fromJson({
        'id': 1,
        'title': 'Week 1',
        'anonymous_state': null,
      });

      expect(topic.anonymousState, isNull);
    });
  });
}
