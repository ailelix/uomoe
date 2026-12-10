import 'package:flutter/foundation.dart';

/// How long before a due date a reminder fires (`notifications.dueLeads`).
enum DueLead {
  oneHour(Duration(hours: 1)),
  threeHours(Duration(hours: 3)),
  oneDay(Duration(days: 1)),
  twoDays(Duration(days: 2));

  const DueLead(this.duration);

  final Duration duration;
}

/// What a notification is about.
enum NotificationKind { due, inbox, announcement, sessionExpired }

/// Stable 31-bit notification id: the kind in the top bits, then the Canvas
/// id and a 4-bit [slot] (due reminders use it for plannable type and lead).
///
/// Re-notifying the same conversation or announcement reuses the id, so the
/// system replaces the earlier notification instead of stacking a duplicate.
int notificationId(NotificationKind kind, int canvasId, [int slot = 0]) {
  assert(slot >= 0 && slot < 16);
  return (kind.index << 28) | ((canvasId * 16 + slot) & 0x0FFFFFFF);
}

/// Raw facts a notification shows; `notification_text.dart` turns them into
/// localized copy.
@immutable
class NotificationContent {
  const NotificationContent({
    required this.title,
    this.courseName,
    this.preview,
    this.lead,
  });

  /// Assignment name, conversation subject or announcement title.
  final String title;
  final String? courseName;

  /// Latest message text (inbox only).
  final String? preview;

  /// Which reminder this is (due only).
  final DueLead? lead;
}

/// A notification to show now.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.route,
    required this.content,
  });

  final int id;
  final NotificationKind kind;

  /// go_router location opened when the notification is tapped.
  final String route;
  final NotificationContent content;
}

/// A due reminder to fire at [fireAt].
@immutable
class DueReminder {
  const DueReminder({
    required this.id,
    required this.fireAt,
    required this.route,
    required this.content,
  });

  final int id;
  final DateTime fireAt;
  final String route;
  final NotificationContent content;
}

/// Per-account record of what has already been notified or scheduled.
@immutable
class NotificationState {
  const NotificationState({
    required this.baselined,
    required this.conversationSeenAt,
    required this.announcedAt,
    required this.scheduledDue,
    required this.expiredNotified,
  });

  const NotificationState.empty()
    : baselined = false,
      conversationSeenAt = const {},
      announcedAt = const {},
      scheduledDue = const {},
      expiredNotified = false;

  /// Whether the first sync for this account has recorded existing messages.
  final bool baselined;

  /// Conversation id → latest `last_message_at` already handled.
  final Map<int, DateTime> conversationSeenAt;

  /// Announcement id → when it was posted (for pruning).
  final Map<int, DateTime> announcedAt;

  /// Due reminders handed to the OS: id → when it fires. Ones whose time
  /// has passed may be showing in the notification shade.
  final Map<int, DateTime> scheduledDue;

  /// Whether the "sign-in expired" notification was already shown.
  final bool expiredNotified;

  NotificationState copyWith({
    bool? baselined,
    Map<int, DateTime>? conversationSeenAt,
    Map<int, DateTime>? announcedAt,
    Map<int, DateTime>? scheduledDue,
    bool? expiredNotified,
  }) {
    return NotificationState(
      baselined: baselined ?? this.baselined,
      conversationSeenAt: conversationSeenAt ?? this.conversationSeenAt,
      announcedAt: announcedAt ?? this.announcedAt,
      scheduledDue: scheduledDue ?? this.scheduledDue,
      expiredNotified: expiredNotified ?? this.expiredNotified,
    );
  }

  Map<String, Object?> toJson() => {
    'baselined': baselined,
    'conversationSeenAt': _encodeTimes(conversationSeenAt),
    'announcedAt': _encodeTimes(announcedAt),
    'scheduledDue': _encodeTimes(scheduledDue),
    'expiredNotified': expiredNotified,
  };

  factory NotificationState.fromJson(Map<String, Object?> json) {
    return NotificationState(
      baselined: json['baselined'] == true,
      conversationSeenAt: _decodeTimes(json['conversationSeenAt']),
      announcedAt: _decodeTimes(json['announcedAt']),
      scheduledDue: _decodeTimes(json['scheduledDue']),
      expiredNotified: json['expiredNotified'] == true,
    );
  }

  static Map<String, String> _encodeTimes(Map<int, DateTime> times) => {
    for (final e in times.entries)
      '${e.key}': e.value.toUtc().toIso8601String(),
  };

  static Map<int, DateTime> _decodeTimes(Object? raw) {
    if (raw is! Map) return const {};
    final result = <int, DateTime>{};
    raw.forEach((key, value) {
      final id = int.tryParse('$key');
      final time = value is String ? DateTime.tryParse(value) : null;
      if (id != null && time != null) result[id] = time;
    });
    return result;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationState &&
          baselined == other.baselined &&
          mapEquals(conversationSeenAt, other.conversationSeenAt) &&
          mapEquals(announcedAt, other.announcedAt) &&
          mapEquals(scheduledDue, other.scheduledDue) &&
          expiredNotified == other.expiredNotified;

  @override
  int get hashCode => Object.hash(
    baselined,
    Object.hashAllUnordered(
      conversationSeenAt.entries.map((e) => (e.key, e.value)),
    ),
    Object.hashAllUnordered(announcedAt.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(scheduledDue.entries.map((e) => (e.key, e.value))),
    expiredNotified,
  );
}
