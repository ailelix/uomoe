import 'package:flutter/foundation.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/notifications/notification_model.dart';

/// Plannable types that get due reminders, in slot order for
/// [notificationId].
const List<String> dueReminderTypes = [
  'assignment',
  'quiz',
  'discussion_topic',
  'wiki_page',
];

/// Most due reminders kept scheduled at once (iOS holds at most 64 pending).
const int maxDueReminders = 60;

/// How long announcement ids are remembered after posting.
const Duration announcedRetention = Duration(days: 60);

/// The notification switches that affect what [computeSync] produces.
@immutable
class NotificationPrefs {
  const NotificationPrefs({
    required this.notifyDue,
    required this.notifyInbox,
    required this.notifyAnnouncements,
    required this.dueLeads,
  });

  final bool notifyDue;
  final bool notifyInbox;
  final bool notifyAnnouncements;
  final Set<DueLead> dueLeads;

  NotificationPrefs copyWith({Set<DueLead>? dueLeads}) => NotificationPrefs(
    notifyDue: notifyDue,
    notifyInbox: notifyInbox,
    notifyAnnouncements: notifyAnnouncements,
    dueLeads: dueLeads ?? this.dueLeads,
  );
}

/// Canvas data fetched for one sync.
@immutable
class SyncInput {
  const SyncInput({
    required this.planner,
    required this.conversations,
    required this.announcements,
    required this.courseNamesById,
  });

  final List<PlannerItem> planner;
  final List<Conversation> conversations;
  final List<Announcement> announcements;
  final Map<int, String> courseNamesById;
}

@immutable
class SyncResult {
  const SyncResult({
    required this.toShow,
    required this.reminders,
    required this.next,
  });

  /// Notifications to show now.
  final List<AppNotification> toShow;

  /// The full set of due reminders that should be scheduled after this sync
  /// (replacing whatever was scheduled before).
  final List<DueReminder> reminders;

  final NotificationState next;
}

/// Decides what to notify and schedule given the [previous] state and fresh
/// Canvas data. Pure: no IO, no clock.
SyncResult computeSync({
  required NotificationState previous,
  required SyncInput input,
  required NotificationPrefs prefs,
  required DateTime now,
}) {
  final notify = previous.baselined;
  final toShow = <AppNotification>[];

  // Only conversations on the current first page are kept: one that drops off
  // and later gets a new message comes back with a newer timestamp anyway.
  final seenAt = <int, DateTime>{};
  for (final c in input.conversations) {
    final at = c.lastMessageAt;
    if (at == null) continue;
    final seen = previous.conversationSeenAt[c.id];
    final isNew = seen == null || at.isAfter(seen);
    seenAt[c.id] = seen != null && seen.isAfter(at) ? seen : at;
    final authored = c.lastAuthoredMessageAt;
    final selfAuthored = authored != null && !authored.isBefore(at);
    if (notify && prefs.notifyInbox && isNew && c.isUnread && !selfAuthored) {
      toShow.add(
        AppNotification(
          id: notificationId(NotificationKind.inbox, c.id),
          kind: NotificationKind.inbox,
          route: '/messages/conversations/${c.id}',
          content: NotificationContent(
            title: c.subject,
            courseName: c.contextName,
            preview: c.lastMessage,
          ),
        ),
      );
    }
  }

  final cutoff = now.subtract(announcedRetention);
  final announcedAt = <int, DateTime>{
    for (final e in previous.announcedAt.entries)
      if (e.value.isAfter(cutoff)) e.key: e.value,
  };
  for (final a in input.announcements) {
    if (announcedAt.containsKey(a.id)) continue;
    announcedAt[a.id] = a.postedAt ?? now;
    if (!notify || !prefs.notifyAnnouncements || a.readState == 'read') {
      continue;
    }
    final courseId = _courseIdOf(a.contextCode);
    toShow.add(
      AppNotification(
        id: notificationId(NotificationKind.announcement, a.id),
        kind: NotificationKind.announcement,
        route: courseId == null
            ? '/messages'
            : '/courses/$courseId/announcements/${a.id}',
        content: NotificationContent(
          title: a.title,
          courseName: courseId == null ? null : input.courseNamesById[courseId],
        ),
      ),
    );
  }

  final reminders = prefs.notifyDue
      ? _dueReminders(input.planner, prefs.dueLeads, now)
      : const <DueReminder>[];

  return SyncResult(
    toShow: toShow,
    reminders: reminders,
    next: NotificationState(
      baselined: true,
      conversationSeenAt: seenAt,
      announcedAt: announcedAt,
      scheduledDue: {for (final r in reminders) r.id: r.fireAt},
      expiredNotified: false,
    ),
  );
}

List<DueReminder> _dueReminders(
  List<PlannerItem> planner,
  Set<DueLead> leads,
  DateTime now,
) {
  final reminders = <DueReminder>[];
  for (final item in planner) {
    final typeIndex = dueReminderTypes.indexOf(item.plannableType);
    final due = item.plannableDate;
    if (typeIndex < 0 || due == null || !due.isAfter(now)) continue;
    if (item.submitted ||
        item.dismissed ||
        (item.override?.markedComplete ?? false)) {
      continue;
    }
    final route = _dueRoute(item);
    for (final lead in leads) {
      final fireAt = due.subtract(lead.duration);
      if (!fireAt.isAfter(now)) continue;
      reminders.add(
        DueReminder(
          id: notificationId(
            NotificationKind.due,
            item.plannableId,
            typeIndex * 4 + lead.index,
          ),
          fireAt: fireAt,
          route: route,
          content: NotificationContent(
            title: item.title,
            courseName: item.contextName,
            lead: lead,
          ),
        ),
      );
    }
  }
  reminders.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return reminders.length > maxDueReminders
      ? reminders.sublist(0, maxDueReminders)
      : reminders;
}

String _dueRoute(PlannerItem item) {
  final courseId = item.courseId;
  if (item.plannableType == 'assignment' && courseId != null) {
    return '/courses/$courseId/assignments/${item.plannableId}';
  }
  final url = item.htmlUrl;
  if (url != null) {
    final target = linkTargetFor(url);
    if (target is AppRoute) return target.location;
  }
  return '/todo';
}

int? _courseIdOf(String? contextCode) {
  if (contextCode == null || !contextCode.startsWith('course_')) return null;
  return int.tryParse(contextCode.substring('course_'.length));
}
