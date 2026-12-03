import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_detail_page.dart';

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
