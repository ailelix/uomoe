import 'json_helpers.dart';

class DiscussionParticipant {
  const DiscussionParticipant({
    required this.id,
    required this.displayName,
    this.avatarImageUrl,
  });

  final int id;
  final String displayName;
  final Uri? avatarImageUrl;

  factory DiscussionParticipant.fromJson(Map<String, Object?> json) {
    return DiscussionParticipant(
      id: (json['id'] as num).toInt(),
      displayName: (json['display_name'] as String?) ?? '',
      avatarImageUrl: parseUri(json['avatar_image_url']),
    );
  }
}

class DiscussionTopic {
  const DiscussionTopic({
    required this.id,
    required this.title,
    this.messageHtml,
    this.postedAt,
    this.lastReplyAt,
    this.authorName,
    this.authorAvatarUrl,
    this.discussionSubentryCount = 0,
    this.unreadCount = 0,
    this.readState,
    this.pinned = false,
    this.locked = false,
    this.htmlUrl,
    this.anonymousState,
  });

  final int id;
  final String title;
  final String? messageHtml;
  final DateTime? postedAt;
  final DateTime? lastReplyAt;
  final String? authorName;
  final Uri? authorAvatarUrl;
  final int discussionSubentryCount;
  final int unreadCount;
  final String? readState;
  final bool pinned;
  final bool locked;
  final Uri? htmlUrl;

  /// Canvas anonymity mode (`partial_anonymity`, `full_anonymity`, …).
  ///
  /// Anonymous topics deliberately return 404 from the topic and `/view` API
  /// endpoints, so the app falls back to the cached list entry.
  final String? anonymousState;

  factory DiscussionTopic.fromJson(Map<String, Object?> json) {
    final author = json['author'];
    final authorMap = author is Map ? author : null;
    return DiscussionTopic(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      messageHtml: json['message'] as String?,
      postedAt: parseDate(json['posted_at']),
      lastReplyAt: parseDate(json['last_reply_at']),
      authorName: authorMap?['display_name'] as String?,
      authorAvatarUrl: parseUri(authorMap?['avatar_image_url']),
      discussionSubentryCount: parseInt(json['discussion_subentry_count']) ?? 0,
      unreadCount: parseInt(json['unread_count']) ?? 0,
      readState: json['read_state'] as String?,
      pinned: (json['pinned'] as bool?) ?? false,
      locked: (json['locked'] as bool?) ?? false,
      htmlUrl: parseUri(json['html_url']),
      anonymousState: json['anonymous_state'] as String?,
    );
  }
}

class DiscussionEntry {
  const DiscussionEntry({
    required this.id,
    this.userId,
    this.parentId,
    this.messageHtml,
    this.createdAt,
    this.updatedAt,
    this.deleted = false,
    this.replies = const [],
  });

  final int id;
  final int? userId;
  final int? parentId;
  final String? messageHtml;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool deleted;
  final List<DiscussionEntry> replies;

  factory DiscussionEntry.fromJson(Map<String, Object?> json) {
    return DiscussionEntry(
      id: (json['id'] as num).toInt(),
      userId: parseInt(json['user_id']),
      parentId: parseInt(json['parent_id']),
      messageHtml: json['message'] as String?,
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
      deleted: (json['deleted'] as bool?) ?? false,
      replies: parseObjectList(json['replies'], DiscussionEntry.fromJson),
    );
  }
}

class DiscussionThread {
  const DiscussionThread({
    required this.entries,
    required this.participants,
    this.unreadEntryIds = const [],
  });

  final List<DiscussionEntry> entries;
  final Map<int, DiscussionParticipant> participants;
  final List<int> unreadEntryIds;

  factory DiscussionThread.fromJson(Map<String, Object?> json) {
    final rawUnread = json['unread_entries'];
    final unread = <int>[
      if (rawUnread is List)
        for (final id in rawUnread)
          if (id is num) id.toInt(),
    ];
    final participantList = parseObjectList(
      json['participants'],
      DiscussionParticipant.fromJson,
    );
    return DiscussionThread(
      entries: parseObjectList(json['view'], DiscussionEntry.fromJson),
      participants: {for (final p in participantList) p.id: p},
      unreadEntryIds: unread,
    );
  }
}
