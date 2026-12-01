import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/reply_tree.dart';

void main() {
  group('flattenReplies', () {
    test('returns empty list for empty input', () {
      expect(flattenReplies(const []), isEmpty);
    });

    test('depth-5 chain caps indent at 3 and sets replyingToName on 5th row', () {
      final participants = {
        1: const DiscussionParticipant(id: 1, displayName: 'Alice'),
        2: const DiscussionParticipant(id: 2, displayName: 'Bob'),
        3: const DiscussionParticipant(id: 3, displayName: 'Carol'),
        4: const DiscussionParticipant(id: 4, displayName: 'Dave'),
        5: const DiscussionParticipant(id: 5, displayName: 'Eve'),
      };

      const entry5 = DiscussionEntry(id: 5, userId: 5, parentId: 4);
      const entry4 = DiscussionEntry(
        id: 4,
        userId: 4,
        parentId: 3,
        replies: [entry5],
      );
      const entry3 = DiscussionEntry(
        id: 3,
        userId: 3,
        parentId: 2,
        replies: [entry4],
      );
      const entry2 = DiscussionEntry(
        id: 2,
        userId: 2,
        parentId: 1,
        replies: [entry3],
      );
      const entry1 = DiscussionEntry(
        id: 1,
        userId: 1,
        replies: [entry2],
      );

      final rows = flattenReplies([entry1], participants: participants);

      expect(rows.map((r) => r.entry.id).toList(), [1, 2, 3, 4, 5]);
      expect(rows.map((r) => r.indent).toList(), [0, 1, 2, 3, 3]);
      expect(rows[0].replyingToName, isNull);
      expect(rows[1].replyingToName, isNull);
      expect(rows[2].replyingToName, isNull);
      expect(rows[3].replyingToName, isNull);
      expect(rows[4].replyingToName, 'Dave');
    });

    test('preserves depth-first sibling order across branches', () {
      const roots = [
        DiscussionEntry(
          id: 1,
          userId: 10,
          replies: [
            DiscussionEntry(
              id: 2,
              userId: 20,
              parentId: 1,
              replies: [
                DiscussionEntry(id: 3, userId: 30, parentId: 2),
              ],
            ),
            DiscussionEntry(id: 4, userId: 40, parentId: 1),
          ],
        ),
        DiscussionEntry(
          id: 5,
          userId: 50,
          replies: [
            DiscussionEntry(id: 6, userId: 60, parentId: 5),
          ],
        ),
      ];

      final rows = flattenReplies(roots);

      expect(rows.map((r) => r.entry.id).toList(), [1, 2, 3, 4, 5, 6]);
      expect(rows.map((r) => r.indent).toList(), [0, 1, 2, 1, 0, 1]);
      expect(rows.every((r) => r.replyingToName == null), isTrue);
    });

    test('respects custom maxIndent and sets replyingToName beyond cap', () {
      final participants = {
        1: const DiscussionParticipant(id: 1, displayName: 'One'),
        2: const DiscussionParticipant(id: 2, displayName: 'Two'),
        3: const DiscussionParticipant(id: 3, displayName: 'Three'),
      };
      const roots = [
        DiscussionEntry(
          id: 1,
          userId: 1,
          replies: [
            DiscussionEntry(
              id: 2,
              userId: 2,
              parentId: 1,
              replies: [
                DiscussionEntry(id: 3, userId: 3, parentId: 2),
              ],
            ),
          ],
        ),
      ];

      final rows = flattenReplies(
        roots,
        maxIndent: 1,
        participants: participants,
      );

      expect(rows.map((r) => r.indent).toList(), [0, 1, 1]);
      expect(rows[0].replyingToName, isNull);
      expect(rows[1].replyingToName, isNull);
      expect(rows[2].replyingToName, 'Two');
    });

    test('returns null replyingToName when parent author is unknown', () {
      const roots = [
        DiscussionEntry(
          id: 1,
          userId: 99,
          replies: [
            DiscussionEntry(id: 2, userId: 100, parentId: 1),
          ],
        ),
      ];

      final rows = flattenReplies(roots, maxIndent: 0);

      expect(rows.map((r) => r.indent).toList(), [0, 0]);
      expect(rows[1].replyingToName, isNull);
    });

    test('supports authorNameOf override', () {
      const roots = [
        DiscussionEntry(
          id: 1,
          replies: [
            DiscussionEntry(id: 2, parentId: 1),
          ],
        ),
      ];

      final rows = flattenReplies(
        roots,
        maxIndent: 0,
        authorNameOf: (entry) => entry.id == 1 ? 'Custom Author' : null,
      );

      expect(rows[1].replyingToName, 'Custom Author');
    });
  });

  group('filterDiscussionTopics & mergeDiscussionPages', () {
    test('excludes topics with announcements URL and deduplicates pages', () {
      final t1 = DiscussionTopic(
        id: 1,
        title: 'Topic 1',
        htmlUrl: Uri.parse(
          'https://canvas.manchester.ac.uk/courses/10/discussion_topics/1',
        ),
      );
      final announcement = DiscussionTopic(
        id: 2,
        title: 'Announcement',
        htmlUrl: Uri.parse(
          'https://canvas.manchester.ac.uk/courses/10/announcements/2',
        ),
      );
      final t1Duplicate = DiscussionTopic(
        id: 1,
        title: 'Topic 1 stale',
      );
      final t3 = DiscussionTopic(id: 3, title: 'Topic 3');

      final merged = mergeDiscussionPages(
        [t1, announcement],
        [t1Duplicate, t3],
      );

      expect(merged.map((t) => t.id).toList(), [1, 3]);
      expect(merged.first.title, 'Topic 1');
    });
  });
}
