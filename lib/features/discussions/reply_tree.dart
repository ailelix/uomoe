import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// A single flattened row in a Canvas discussion reply thread (spec §6.5.3).
///
/// Depth is capped at `maxIndent` (default 3); rows deeper than `maxIndent`
/// keep `indent == maxIndent` and carry [replyingToName] identifying the
/// immediate parent reply's author when known.
@immutable
class ReplyRow {
  const ReplyRow({
    required this.entry,
    required this.indent,
    this.replyingToName,
  });

  final DiscussionEntry entry;
  final int indent;
  final String? replyingToName;
}

/// Resolves the display name for [entry] from [participants] by `entry.userId`.
///
/// Returns `null` if `entry.userId` is null, absent from [participants], or has
/// a blank display name.
String? resolveEntryAuthorName(
  DiscussionEntry entry,
  Map<int, DiscussionParticipant> participants,
) {
  final userId = entry.userId;
  if (userId == null) return null;
  return _nonEmpty(participants[userId]?.displayName);
}

/// Flattens a tree of [DiscussionEntry] replies depth-first, preserving sibling
/// order at every level (spec §6.5.3).
///
/// - Each row's [ReplyRow.indent] is `min(depth, maxIndent)` (clamping negative
///   [maxIndent] to `0`).
/// - Rows with `depth > maxIndent` carry [ReplyRow.replyingToName] resolved
///   from their immediate parent entry via [authorNameOf] (if provided) or
///   [participants] (`DiscussionThread.participants` keyed by `userId`).
List<ReplyRow> flattenReplies(
  List<DiscussionEntry> roots, {
  int maxIndent = 3,
  Map<int, DiscussionParticipant> participants = const {},
  String? Function(DiscussionEntry entry)? authorNameOf,
}) {
  if (roots.isEmpty) return const [];

  final effectiveMaxIndent = maxIndent < 0 ? 0 : maxIndent;
  final rows = <ReplyRow>[];

  String? nameOf(DiscussionEntry entry) {
    if (authorNameOf != null) {
      return _nonEmpty(authorNameOf(entry));
    }
    return resolveEntryAuthorName(entry, participants);
  }

  void visit(List<DiscussionEntry> entries, int depth, DiscussionEntry? parent) {
    final indent = math.min(depth, effectiveMaxIndent);
    for (final entry in entries) {
      final replyingTo = depth > effectiveMaxIndent && parent != null
          ? nameOf(parent)
          : null;
      rows.add(
        ReplyRow(
          entry: entry,
          indent: indent,
          replyingToName: replyingTo,
        ),
      );
      if (entry.replies.isNotEmpty) {
        visit(entry.replies, depth + 1, entry);
      }
    }
  }

  visit(roots, 0, null);
  return rows;
}

/// Best-effort check for whether a [DiscussionTopic] represents an announcement.
///
/// `DiscussionTopic` in `core` does not expose an `isAnnouncement` flag and
/// Canvas's `GET courses/:id/discussion_topics` excludes announcements unless
/// `only_announcements=true` is passed; this additionally filters any topic
/// whose `htmlUrl` path contains an `announcements` segment.
bool isAnnouncementTopic(DiscussionTopic topic) {
  final segments = topic.htmlUrl?.pathSegments;
  if (segments == null || segments.isEmpty) return false;
  return segments.any((s) => s.toLowerCase() == 'announcements');
}

/// Filters out announcement topics while preserving original order.
List<DiscussionTopic> filterDiscussionTopics(List<DiscussionTopic> topics) {
  return [
    for (final topic in topics)
      if (!isAnnouncementTopic(topic)) topic,
  ];
}

/// Merges page 1 topics with subsequently loaded pages, filtering announcements
/// and deduplicating by `topic.id` (first occurrence wins).
List<DiscussionTopic> mergeDiscussionPages(
  List<DiscussionTopic> firstPage,
  List<DiscussionTopic> extraPages,
) {
  final seenIds = <int>{};
  final merged = <DiscussionTopic>[];

  void addAll(List<DiscussionTopic> topics) {
    for (final topic in topics) {
      if (isAnnouncementTopic(topic)) continue;
      if (seenIds.add(topic.id)) {
        merged.add(topic);
      }
    }
  }

  addAll(firstPage);
  addAll(extraPages);
  return merged;
}

String? _nonEmpty(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}
