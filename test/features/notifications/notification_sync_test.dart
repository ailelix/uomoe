import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_sync.dart';

final now = DateTime.utc(2026, 12, 10, 12);

const allOn = NotificationPrefs(
  notifyDue: true,
  notifyInbox: true,
  notifyAnnouncements: true,
  dueLeads: {DueLead.oneDay, DueLead.oneHour},
);

Conversation convo(
  int id, {
  required DateTime at,
  String state = 'unread',
  DateTime? authoredAt,
}) => Conversation(
  id: id,
  subject: 'Subject $id',
  workflowState: state,
  lastMessage: 'Body $id',
  lastMessageAt: at,
  lastAuthoredMessageAt: authoredAt,
  contextName: 'COMP101',
);

Announcement announcement(
  int id, {
  String? readState = 'unread',
  int course = 5,
}) => Announcement(
  id: id,
  title: 'Notice $id',
  postedAt: now.subtract(const Duration(days: 1)),
  contextCode: 'course_$course',
  readState: readState,
);

PlannerItem item(
  int id, {
  DateTime? due,
  String type = 'assignment',
  bool submitted = false,
  bool dismissed = false,
  bool markedComplete = false,
  Uri? htmlUrl,
}) => PlannerItem(
  plannableType: type,
  plannableId: id,
  title: 'Task $id',
  courseId: 5,
  contextName: 'COMP101',
  plannableDate: due,
  htmlUrl: htmlUrl,
  submitted: submitted,
  dismissed: dismissed,
  override: markedComplete
      ? const PlannerOverride(id: 1, markedComplete: true)
      : null,
);

SyncInput input({
  List<PlannerItem> planner = const [],
  List<Conversation> conversations = const [],
  List<Announcement> announcements = const [],
}) => SyncInput(
  planner: planner,
  conversations: conversations,
  announcements: announcements,
  courseNamesById: const {5: 'COMP101'},
);

NotificationState baselined() =>
    NotificationState.empty().copyWith(baselined: true);

void main() {
  test('first run only baselines', () {
    final result = computeSync(
      previous: NotificationState.empty(),
      input: input(
        conversations: [convo(1, at: now)],
        announcements: [announcement(9)],
      ),
      prefs: allOn,
      now: now,
    );

    expect(result.toShow, isEmpty);
    expect(result.next.baselined, isTrue);
    expect(result.next.conversationSeenAt, {1: now});
    expect(result.next.announcedAt.keys, [9]);
  });

  test('state json round-trip', () {
    final state = NotificationState(
      baselined: true,
      conversationSeenAt: {1: now},
      announcedAt: {9: now.subtract(const Duration(days: 2))},
      scheduledDue: {3: now, 4: now.add(const Duration(hours: 1))},
      expiredNotified: true,
    );
    expect(NotificationState.fromJson(state.toJson()), state);
  });

  test('new unread conversation notifies once', () {
    final first = computeSync(
      previous: baselined(),
      input: input(conversations: [convo(1, at: now)]),
      prefs: allOn,
      now: now,
    );
    expect(first.toShow.map((n) => n.kind), [NotificationKind.inbox]);
    expect(first.toShow.single.route, '/messages/conversations/1');
    expect(first.toShow.single.content.preview, 'Body 1');

    final second = computeSync(
      previous: first.next,
      input: input(conversations: [convo(1, at: now)]),
      prefs: allOn,
      now: now,
    );
    expect(second.toShow, isEmpty);

    final reply = computeSync(
      previous: second.next,
      input: input(
        conversations: [convo(1, at: now.add(const Duration(minutes: 5)))],
      ),
      prefs: allOn,
      now: now,
    );
    expect(reply.toShow, hasLength(1));
  });

  test('read conversation does not notify', () {
    final result = computeSync(
      previous: baselined(),
      input: input(
        conversations: [convo(1, at: now, state: 'read')],
      ),
      prefs: allOn,
      now: now,
    );
    expect(result.toShow, isEmpty);
  });

  test('self-authored message does not notify', () {
    final result = computeSync(
      previous: baselined(),
      input: input(
        conversations: [convo(1, at: now, authoredAt: now)],
      ),
      prefs: allOn,
      now: now,
    );
    expect(result.toShow, isEmpty);
    expect(result.next.conversationSeenAt[1], now);
  });

  test('read announcement does not notify', () {
    final result = computeSync(
      previous: baselined(),
      input: input(announcements: [announcement(9, readState: 'read')]),
      prefs: allOn,
      now: now,
    );
    expect(result.toShow, isEmpty);
    expect(result.next.announcedAt.containsKey(9), isTrue);
  });

  test('new unread announcement notifies', () {
    final result = computeSync(
      previous: baselined(),
      input: input(announcements: [announcement(9)]),
      prefs: allOn,
      now: now,
    );
    final n = result.toShow.single;
    expect(n.kind, NotificationKind.announcement);
    expect(n.route, '/courses/5/announcements/9');
    expect(n.content.courseName, 'COMP101');
    expect(n.content.title, 'Notice 9');
  });

  test('announcedAt prunes entries older than 60 days', () {
    final previous = baselined().copyWith(
      announcedAt: {
        1: now.subtract(const Duration(days: 61)),
        2: now.subtract(const Duration(days: 59)),
      },
    );
    final result = computeSync(
      previous: previous,
      input: input(),
      prefs: allOn,
      now: now,
    );
    expect(result.next.announcedAt.keys, [2]);
  });

  test('same input twice yields same notification ids', () {
    List<int> ids() => computeSync(
      previous: baselined(),
      input: input(
        conversations: [convo(1, at: now)],
        announcements: [announcement(9)],
      ),
      prefs: allOn,
      now: now,
    ).toShow.map((n) => n.id).toList();

    expect(ids(), ids());
    expect(ids().toSet(), hasLength(2));
  });

  test('due filters', () {
    final due = now.add(const Duration(days: 3));
    final result = computeSync(
      previous: baselined(),
      input: input(
        planner: [
          item(1, due: due),
          item(2, due: due, submitted: true),
          item(3, due: due, markedComplete: true),
          item(4, due: due, dismissed: true),
          item(5, due: due, type: 'planner_note'),
          item(6, due: due, type: 'calendar_event'),
          item(7, due: due, type: 'announcement'),
          item(8, due: due, type: 'quiz'),
          item(10, due: due, type: 'discussion_topic'),
          item(11, due: due, type: 'wiki_page'),
        ],
      ),
      prefs: allOn,
      now: now,
    );
    final titles = result.reminders.map((r) => r.content.title).toSet();
    expect(titles, {'Task 1', 'Task 8', 'Task 10', 'Task 11'});
  });

  test('null and past dates are skipped', () {
    final result = computeSync(
      previous: baselined(),
      input: input(
        planner: [
          item(1),
          item(2, due: now.subtract(const Duration(hours: 1))),
        ],
      ),
      prefs: allOn,
      now: now,
    );
    expect(result.reminders, isEmpty);
  });

  test('leads produce one reminder per future lead', () {
    final due = now.add(const Duration(hours: 2));
    final result = computeSync(
      previous: baselined(),
      input: input(planner: [item(1, due: due)]),
      prefs: allOn,
      now: now,
    );
    final r = result.reminders.single;
    expect(r.fireAt, due.subtract(const Duration(hours: 1)));
    expect(r.content.lead, DueLead.oneHour);
    expect(r.content.courseName, 'COMP101');
    expect(r.route, '/courses/5/assignments/1');
    expect(result.next.scheduledDue, {r.id: r.fireAt});
  });

  test('reminders capped at 60 nearest', () {
    final items = [
      for (var i = 0; i < 80; i++)
        item(i + 1, due: now.add(Duration(days: 2, hours: 80 - i))),
    ];
    final result = computeSync(
      previous: baselined(),
      input: input(planner: items),
      prefs: allOn.copyWith(dueLeads: {DueLead.oneHour}),
      now: now,
    );
    expect(result.reminders, hasLength(60));
    final fireTimes = result.reminders.map((r) => r.fireAt).toList();
    final allTimes = [
      for (final i in items)
        i.plannableDate!.subtract(const Duration(hours: 1)),
    ]..sort();
    expect(fireTimes, allTimes.take(60).toList());
  });

  test('submitted item drops out of reminders', () {
    final due = now.add(const Duration(days: 3));
    final first = computeSync(
      previous: baselined(),
      input: input(planner: [item(1, due: due)]),
      prefs: allOn,
      now: now,
    );
    expect(first.reminders, isNotEmpty);

    final second = computeSync(
      previous: first.next,
      input: input(planner: [item(1, due: due, submitted: true)]),
      prefs: allOn,
      now: now,
    );
    expect(second.reminders, isEmpty);
    expect(second.next.scheduledDue, isEmpty);
  });

  test('disabled kinds produce nothing but still advance state', () {
    final result = computeSync(
      previous: baselined(),
      input: input(
        planner: [item(1, due: now.add(const Duration(days: 3)))],
        conversations: [convo(1, at: now)],
        announcements: [announcement(9)],
      ),
      prefs: const NotificationPrefs(
        notifyDue: false,
        notifyInbox: false,
        notifyAnnouncements: false,
        dueLeads: {DueLead.oneDay},
      ),
      now: now,
    );
    expect(result.toShow, isEmpty);
    expect(result.reminders, isEmpty);
    expect(result.next.conversationSeenAt, {1: now});
    expect(result.next.announcedAt.containsKey(9), isTrue);
  });

  test('quiz routes through linkTargetFor', () {
    final url = Uri.parse(
      'https://canvas.manchester.ac.uk/courses/5/quizzes/9',
    );
    final target = linkTargetFor(url);
    final expected = target is AppRoute ? target.location : '/todo';

    final result = computeSync(
      previous: baselined(),
      input: input(
        planner: [
          item(
            9,
            due: now.add(const Duration(days: 3)),
            type: 'quiz',
            htmlUrl: url,
          ),
        ],
      ),
      prefs: allOn,
      now: now,
    );
    expect(result.reminders.first.route, expected);
  });

  test('notification ids are distinct across kinds and leads', () {
    final ids = {
      notificationId(NotificationKind.due, 1, 0),
      notificationId(NotificationKind.due, 1, 1),
      notificationId(NotificationKind.inbox, 1),
      notificationId(NotificationKind.announcement, 1),
      notificationId(NotificationKind.sessionExpired, 0),
    };
    expect(ids, hasLength(5));
    expect(ids.every((id) => id > 0 && id < (1 << 31)), isTrue);
  });
}
