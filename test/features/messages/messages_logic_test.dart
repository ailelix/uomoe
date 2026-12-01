import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/messages/messages_logic.dart';

void main() {
  group('mergeTimeline', () {
    test('returns empty list when both inputs are empty', () {
      expect(mergeTimeline(const [], const []), isEmpty);
    });

    test('sorts conversations and announcements descending by timestamp', () {
      final c1 = Conversation(
        id: 1,
        subject: 'Older conv',
        lastMessageAt: DateTime.utc(2026, 12, 1, 9, 0),
      );
      final c2 = Conversation(
        id: 2,
        subject: 'Newest conv',
        lastMessageAt: DateTime.utc(2026, 12, 1, 12, 0),
      );
      final a1 = Announcement(
        id: 10,
        title: 'Middle announcement',
        postedAt: DateTime.utc(2026, 12, 1, 10, 30),
      );
      final a2 = Announcement(
        id: 11,
        title: 'Oldest announcement',
        postedAt: DateTime.utc(2026, 12, 1, 8, 0),
      );

      final merged = mergeTimeline([c1, c2], [a1, a2]);

      expect(merged, hasLength(4));
      expect((merged[0] as ConversationEntry).conversation.id, 2);
      expect((merged[1] as AnnouncementEntry).announcement.id, 10);
      expect((merged[2] as ConversationEntry).conversation.id, 1);
      expect((merged[3] as AnnouncementEntry).announcement.id, 11);
    });

    test('breaks timestamp ties with conversation before announcement and preserves input order within kind', () {
      final t = DateTime.utc(2026, 12, 1, 12, 0);
      final c1 = Conversation(id: 1, lastMessageAt: t);
      final c2 = Conversation(id: 2, lastMessageAt: t);
      final a1 = Announcement(id: 10, title: 'A1', postedAt: t);
      final a2 = Announcement(id: 11, title: 'A2', postedAt: t);

      final merged = mergeTimeline([c1, c2], [a1, a2]);

      expect(merged, hasLength(4));
      expect(merged[0], isA<ConversationEntry>());
      expect((merged[0] as ConversationEntry).conversation.id, 1);
      expect(merged[1], isA<ConversationEntry>());
      expect((merged[1] as ConversationEntry).conversation.id, 2);
      expect(merged[2], isA<AnnouncementEntry>());
      expect((merged[2] as AnnouncementEntry).announcement.id, 10);
      expect(merged[3], isA<AnnouncementEntry>());
      expect((merged[3] as AnnouncementEntry).announcement.id, 11);
    });

    test('places undated entries last with conversations before announcements', () {
      final datedConv = Conversation(
        id: 1,
        lastMessageAt: DateTime.utc(2026, 12, 1, 9, 0),
      );
      const undatedConv = Conversation(id: 2);
      final datedAnn = Announcement(
        id: 10,
        title: 'Dated',
        postedAt: DateTime.utc(2026, 12, 1, 10, 0),
      );
      const undatedAnn = Announcement(id: 11, title: 'Undated');

      final merged = mergeTimeline(
        [undatedConv, datedConv],
        [undatedAnn, datedAnn],
      );

      expect(merged, hasLength(4));
      expect((merged[0] as AnnouncementEntry).announcement.id, 10);
      expect(merged[0].at, DateTime.utc(2026, 12, 1, 10, 0));
      expect((merged[1] as ConversationEntry).conversation.id, 1);
      expect((merged[2] as ConversationEntry).conversation.id, 2);
      expect(merged[2].at, isNull);
      expect((merged[3] as AnnouncementEntry).announcement.id, 11);
      expect(merged[3].at, isNull);
    });
  });

  group('messagesBadge & unreadAnnouncementsCount', () {
    test('sums inboxUnread and announcements where readState != read', () {
      final announcements = [
        const Announcement(id: 1, title: 'Unread', readState: 'unread'),
        const Announcement(id: 2, title: 'Null state', readState: null),
        const Announcement(id: 3, title: 'Read', readState: 'read'),
        const Announcement(id: 4, title: 'Other', readState: 'active'),
      ];

      expect(unreadAnnouncementsCount(announcements), 3);
      expect(
        messagesBadge(inboxUnread: 2, recentAnnouncements: announcements),
        5,
      );
    });

    test('excludes locally read announcements and clamps negative inboxUnread to 0', () {
      final announcements = [
        const Announcement(id: 1, title: 'Unread 1', readState: 'unread'),
        const Announcement(id: 2, title: 'Unread 2', readState: null),
        const Announcement(id: 3, title: 'Already read', readState: 'read'),
      ];

      expect(
        messagesBadge(
          inboxUnread: 4,
          recentAnnouncements: announcements,
          locallyReadAnnouncementIds: const {1, 3},
        ),
        5,
      );
      expect(
        messagesBadge(
          inboxUnread: -3,
          recentAnnouncements: announcements,
          locallyReadAnnouncementIds: const {1, 2},
        ),
        0,
      );
    });
  });

  group('scopeForInboxFilter', () {
    test('maps inbox, unread, and sent filters to ConversationScope', () {
      expect(scopeForInboxFilter(InboxFilter.inbox), ConversationScope.inbox);
      expect(scopeForInboxFilter(InboxFilter.unread), ConversationScope.unread);
      expect(scopeForInboxFilter(InboxFilter.sent), ConversationScope.sent);
    });
  });

  group('courseIdForAnnouncement', () {
    test('extracts course id from contextCode', () {
      const a = Announcement(
        id: 1,
        title: 'Test',
        contextCode: 'course_12345',
      );
      expect(courseIdForAnnouncement(a), 12345);
    });

    test('falls back to htmlUrl path when contextCode is missing or non-course', () {
      final a = Announcement(
        id: 2,
        title: 'Test',
        contextCode: 'group_99',
        htmlUrl: Uri.parse(
          'https://canvas.manchester.ac.uk/courses/6789/discussion_topics/2',
        ),
      );
      expect(courseIdForAnnouncement(a), 6789);
    });

    test('returns null when neither contextCode nor htmlUrl carries a course id', () {
      const a = Announcement(id: 3, title: 'Orphan');
      expect(courseIdForAnnouncement(a), isNull);
    });
  });

  group('deduplicateRecipients', () {
    test('removes duplicate ids and excluded ids while preserving order', () {
      const r1 = Recipient(id: '10', name: 'Alice');
      const r2 = Recipient(id: '20', name: 'Bob');
      const r1Dup = Recipient(id: '10', name: 'Alice Duplicate');
      const r3 = Recipient(id: '30', name: 'Carol');

      final result = deduplicateRecipients(
        [r1, r2, r1Dup, r3],
        excludeIds: const {'20'},
      );

      expect(result.map((r) => r.id).toList(), ['10', '30']);
      expect(result.first.name, 'Alice');
    });
  });

  group('mergeConversationPages', () {
    test('merges first page and extras deduplicating by id', () {
      const c1 = Conversation(id: 1, subject: 'Fresh 1');
      const c2 = Conversation(id: 2, subject: 'Fresh 2');
      const c2Dup = Conversation(id: 2, subject: 'Stale 2');
      const c3 = Conversation(id: 3, subject: 'Page 2');

      final merged = mergeConversationPages([c1, c2], [c2Dup, c3]);

      expect(merged.map((c) => c.id).toList(), [1, 2, 3]);
      expect(merged[1].subject, 'Fresh 2');
    });
  });

  group('sortConversationMessagesOldestFirst', () {
    test('sorts messages ascending by createdAt with undated last', () {
      final mNew = ConversationMessage(
        id: 3,
        body: 'Latest',
        createdAt: DateTime.utc(2026, 12, 1, 14, 0),
      );
      final mOld = ConversationMessage(
        id: 1,
        body: 'Oldest',
        createdAt: DateTime.utc(2026, 12, 1, 10, 0),
      );
      final mMid = ConversationMessage(
        id: 2,
        body: 'Middle',
        createdAt: DateTime.utc(2026, 12, 1, 12, 0),
      );
      const mUndated = ConversationMessage(id: 4, body: 'Undated');

      final sorted = sortConversationMessagesOldestFirst([
        mNew,
        mUndated,
        mMid,
        mOld,
      ]);

      expect(sorted.map((m) => m.id).toList(), [1, 2, 3, 4]);
    });
  });

  group('compose and display helpers', () {
    test('canSendNewMessage requires at least one recipient and non-blank body', () {
      const r = Recipient(id: '1', name: 'Alice');
      expect(canSendNewMessage(recipients: const [], body: 'Hello'), isFalse);
      expect(canSendNewMessage(recipients: const [r], body: ''), isFalse);
      expect(canSendNewMessage(recipients: const [r], body: '   \n\t '), isFalse);
      expect(canSendNewMessage(recipients: const [r], body: 'Hi!'), isTrue);
    });

    test('conversationParticipantsLabel excludes currentUserId when others exist', () {
      const conv = Conversation(
        id: 1,
        participants: [
          ConversationParticipant(id: 100, name: 'Me'),
          ConversationParticipant(id: 200, name: 'Prof Smith'),
          ConversationParticipant(id: 300, name: 'TA Lee'),
        ],
      );
      expect(
        conversationParticipantsLabel(conv, currentUserId: 100),
        'Prof Smith, TA Lee',
      );

      const selfOnly = Conversation(
        id: 2,
        participants: [ConversationParticipant(id: 100, name: 'Me')],
      );
      expect(conversationParticipantsLabel(selfOnly, currentUserId: 100), 'Me');
    });

    test('resolveMessageAuthorName finds participant by authorId', () {
      const participants = [
        ConversationParticipant(id: 10, name: 'Dr Jones'),
      ];
      expect(
        resolveMessageAuthorName(
          const ConversationMessage(id: 1, authorId: 10),
          participants,
        ),
        'Dr Jones',
      );
      expect(
        resolveMessageAuthorName(
          const ConversationMessage(id: 2, authorId: 99),
          participants,
        ),
        isNull,
      );
    });

    test('parseConversationIdFromLocation extracts conversation id from route path', () {
      expect(parseConversationIdFromLocation('/messages/conversations/42'), 42);
      expect(parseConversationIdFromLocation('/messages/conversations/42/'), 42);
      expect(parseConversationIdFromLocation('/messages'), isNull);
      expect(parseConversationIdFromLocation('/messages/compose'), isNull);
      expect(parseConversationIdFromLocation('/messages/conversations/abc'), isNull);
    });
  });
}
