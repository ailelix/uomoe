import 'package:uomoe/core/uomoe_core.dart';

/// Top-level segment selection in the default Messages segments mode (spec §6.6).
enum MessagesSegment { inbox, announcements }

/// Filter options available in the Inbox segment (spec §6.6; archive is a
/// v1 non-goal per spec §2).
enum InboxFilter { inbox, unread, sent }

/// Maps an [InboxFilter] to the corresponding Canvas [ConversationScope].
ConversationScope scopeForInboxFilter(InboxFilter filter) {
  return switch (filter) {
    InboxFilter.inbox => ConversationScope.inbox,
    InboxFilter.unread => ConversationScope.unread,
    InboxFilter.sent => ConversationScope.sent,
  };
}

/// Unified timeline entry wrapping either a Canvas [Conversation] or a recent
/// course [Announcement] (spec §6.6).
sealed class MessageEntry {
  const MessageEntry();

  /// Chronological timestamp used for timeline ordering, or `null` if undated.
  DateTime? get at;
}

/// Timeline entry representing an Inbox [Conversation].
final class ConversationEntry extends MessageEntry {
  const ConversationEntry(this.conversation);

  final Conversation conversation;

  @override
  DateTime? get at => conversation.lastMessageAt;
}

/// Timeline entry representing a course [Announcement].
final class AnnouncementEntry extends MessageEntry {
  const AnnouncementEntry(this.announcement);

  final Announcement announcement;

  @override
  DateTime? get at => announcement.postedAt;
}

/// Merges [conversations] and [announcements] into a single chronological list
/// sorted descending by [MessageEntry.at].
///
/// Ties break with [ConversationEntry] before [AnnouncementEntry], preserving
/// original input order within the same kind. Undated entries (`at == null`)
/// are placed last (also with conversations before announcements).
List<MessageEntry> mergeTimeline(
  List<Conversation> conversations,
  List<Announcement> announcements,
) {
  final indexed = <({MessageEntry entry, int kindRank, int index})>[
    for (var i = 0; i < conversations.length; i++)
      (entry: ConversationEntry(conversations[i]), kindRank: 0, index: i),
    for (var i = 0; i < announcements.length; i++)
      (entry: AnnouncementEntry(announcements[i]), kindRank: 1, index: i),
  ];

  indexed.sort((a, b) {
    final timeA = a.entry.at;
    final timeB = b.entry.at;
    if (timeA == null && timeB != null) return 1;
    if (timeA != null && timeB == null) return -1;
    if (timeA != null && timeB != null) {
      final byTime = timeB.compareTo(timeA);
      if (byTime != 0) return byTime;
    }
    final byKind = a.kindRank.compareTo(b.kindRank);
    if (byKind != 0) return byKind;
    return a.index.compareTo(b.index);
  });

  return [for (final item in indexed) item.entry];
}

/// Counts recent announcements whose `readState != 'read'` and that have not
/// already been marked read locally during this session.
int unreadAnnouncementsCount(
  List<Announcement> announcements, {
  Set<int> locallyReadIds = const {},
}) {
  var count = 0;
  for (final announcement in announcements) {
    if (announcement.readState != 'read' &&
        !locallyReadIds.contains(announcement.id)) {
      count++;
    }
  }
  return count;
}

/// Computes the total Messages navigation badge count (spec §6.2):
/// unread inbox conversations + unread recent announcements.
int messagesBadge({
  required int inboxUnread,
  required List<Announcement> recentAnnouncements,
  Set<int> locallyReadAnnouncementIds = const {},
}) {
  final safeInbox = inboxUnread < 0 ? 0 : inboxUnread;
  return safeInbox +
      unreadAnnouncementsCount(
        recentAnnouncements,
        locallyReadIds: locallyReadAnnouncementIds,
      );
}

final RegExp _courseContextCodePattern = RegExp(
  r'^course_(\d+)$',
  caseSensitive: false,
);

/// Extracts the numeric Canvas course ID from an announcement's `contextCode`
/// (e.g. `course_123`) or falls back to its `htmlUrl` path (`/courses/:cid/...`).
int? courseIdForAnnouncement(Announcement announcement) {
  final contextCode = announcement.contextCode?.trim();
  if (contextCode != null) {
    final match = _courseContextCodePattern.firstMatch(contextCode);
    if (match != null) {
      return int.tryParse(match.group(1)!);
    }
  }
  final url = announcement.htmlUrl;
  if (url != null) {
    final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length >= 2 && segments[0] == 'courses') {
      return int.tryParse(segments[1]);
    }
  }
  return null;
}

/// Merges a refreshed first page of conversations with subsequently loaded
/// extra pages, preserving first-page order and deduplicating by `id`.
List<Conversation> mergeConversationPages(
  List<Conversation> firstPage,
  List<Conversation> extraPages,
) {
  final seen = <int>{};
  final merged = <Conversation>[];
  for (final conv in firstPage) {
    if (seen.add(conv.id)) {
      merged.add(conv);
    }
  }
  for (final conv in extraPages) {
    if (seen.add(conv.id)) {
      merged.add(conv);
    }
  }
  return merged;
}

/// Sorts conversation messages in email-style oldest→newest order (spec §6.6).
///
/// Undated messages are placed last; ties break by `id` ascending and then
/// original order.
List<ConversationMessage> sortConversationMessagesOldestFirst(
  List<ConversationMessage> messages,
) {
  final indexed = <(int index, ConversationMessage msg)>[
    for (var i = 0; i < messages.length; i++) (i, messages[i]),
  ];
  indexed.sort((a, b) {
    final timeA = a.$2.createdAt;
    final timeB = b.$2.createdAt;
    if (timeA == null && timeB != null) return 1;
    if (timeA != null && timeB == null) return -1;
    if (timeA != null && timeB != null) {
      final byTime = timeA.compareTo(timeB);
      if (byTime != 0) return byTime;
    }
    final byId = a.$2.id.compareTo(b.$2.id);
    if (byId != 0) return byId;
    return a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
}

/// De-duplicates [recipients] by `id` and omits any IDs already present in
/// [excludeIds], preserving first-seen order.
List<Recipient> deduplicateRecipients(
  Iterable<Recipient> recipients, {
  Set<String> excludeIds = const {},
}) {
  final seen = <String>{...excludeIds};
  final result = <Recipient>[];
  for (final recipient in recipients) {
    if (recipient.id.isEmpty) continue;
    if (seen.add(recipient.id)) {
      result.add(recipient);
    }
  }
  return result;
}

/// Returns `true` when a composed message has at least one recipient and a
/// non-blank body (spec §6.6).
bool canSendNewMessage({
  required List<Recipient> recipients,
  required String body,
}) {
  return recipients.isNotEmpty && body.trim().isNotEmpty;
}

/// Formats participant names for a conversation row, hiding [currentUserId]
/// when other participants are present.
String conversationParticipantsLabel(
  Conversation conversation, {
  int? currentUserId,
}) {
  final names = <String>[];
  final otherNames = <String>[];
  for (final p in conversation.participants) {
    final trimmed = p.name.trim();
    if (trimmed.isEmpty) continue;
    names.add(trimmed);
    if (currentUserId == null || p.id != currentUserId) {
      otherNames.add(trimmed);
    }
  }
  final chosen = otherNames.isNotEmpty ? otherNames : names;
  return chosen.join(', ');
}

/// Resolves the author's display name for [message] from [participants], or
/// `null` if unknown.
String? resolveMessageAuthorName(
  ConversationMessage message,
  List<ConversationParticipant> participants,
) {
  final authorId = message.authorId;
  if (authorId == null) return null;
  for (final p in participants) {
    if (p.id == authorId) {
      final trimmed = p.name.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
  }
  return null;
}

/// Extracts the active conversation ID from a go_router [location] matching
/// `/messages/conversations/:id`, or `null` otherwise.
int? parseConversationIdFromLocation(String location) {
  final segments = Uri.parse(location).pathSegments
      .where((s) => s.isNotEmpty)
      .toList();
  if (segments.length == 3 &&
      segments[0] == 'messages' &&
      segments[1] == 'conversations') {
    return int.tryParse(segments[2]);
  }
  return null;
}
