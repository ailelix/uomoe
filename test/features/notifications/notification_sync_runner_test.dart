import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/core/canvas/canvas_http.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/notifications/desktop_reminder_scheduler.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_sync_runner.dart';

import '../../support/fake_http_adapter.dart';
import 'fake_local_notifier.dart';

final now = DateTime.utc(2026, 12, 10, 12);

void main() {
  late Directory tempDir;
  late FakeHttpAdapter adapter;
  late NotificationFeedApi feed;
  late FakeLocalNotifier notifier;
  late SharedPreferences prefs;
  late SessionState session;
  late int? userId;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('runner_test_');
    adapter = FakeHttpAdapter();
    final dio =
        Dio(BaseOptions(baseUrl: 'https://canvas.manchester.ac.uk/api/v1/'))
          ..httpClientAdapter = adapter
          ..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    feed = NotificationFeedApi(
      CanvasHttp(dio: dio, cache: CanvasCache(tempDir), userId: () => 42),
    );
    notifier = FakeLocalNotifier();
    SharedPreferences.setMockInitialValues({
      AppSettings.keyNotificationsEnabled: true,
    });
    prefs = await SharedPreferences.getInstance();
    session = SessionState.signedIn;
    userId = 42;
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  NotificationSyncRunner runner({DesktopReminderScheduler? desktop}) =>
      NotificationSyncRunner(
        prefs: prefs,
        sessionState: () => session,
        userId: () => userId,
        feed: feed,
        notifier: notifier,
        desktopScheduler: desktop,
        clock: () => now,
        systemLocale: () => const Locale('en'),
      );

  void enqueueFeed({
    List<Map<String, Object?>> planner = const [],
    List<Map<String, Object?>> conversations = const [],
    List<Map<String, Object?>> announcements = const [],
  }) {
    FakeResponse json(Object body) => FakeResponse(200, body: jsonEncode(body));
    adapter
      ..enqueue(
        json([
          {'id': 5, 'name': 'COMP101'},
        ]),
      )
      ..enqueue(json(const []))
      ..enqueue(json(planner))
      ..enqueue(json(conversations))
      ..enqueue(json(announcements));
  }

  Map<String, Object?> conversation(int id, DateTime at) => {
    'id': id,
    'subject': 'Subject $id',
    'workflow_state': 'unread',
    'last_message': 'Body $id',
    'last_message_at': at.toIso8601String(),
    'context_name': 'COMP101',
    'participants': const [],
  };

  Map<String, Object?> assignment(int id, DateTime due) => {
    'plannable_type': 'assignment',
    'plannable_id': id,
    'course_id': 5,
    'context_name': 'COMP101',
    'plannable_date': due.toIso8601String(),
    'plannable': {'title': 'Task $id'},
  };

  test('disabled master switch does nothing', () async {
    await prefs.setBool(AppSettings.keyNotificationsEnabled, false);

    await runner().run();

    expect(adapter.requests, isEmpty);
    expect(notifier.shown, isEmpty);
  });

  test('first run baselines then second run notifies new message', () async {
    enqueueFeed(conversations: [conversation(1, now)]);
    await runner().run();
    expect(notifier.shown, isEmpty);

    enqueueFeed(
      conversations: [
        conversation(1, now),
        conversation(2, now.add(const Duration(minutes: 1))),
      ],
    );
    await runner().run();
    expect(notifier.shown.map((n) => n.route), ['/messages/conversations/2']);
    expect(notifier.shownTexts.single.body, 'COMP101: Body 2');
  });

  test('reschedule cancels previous due ids', () async {
    enqueueFeed(planner: [assignment(1, now.add(const Duration(days: 3)))]);
    await runner().run();
    final firstIds = notifier.scheduled.map((r) => r.id).toList();
    expect(firstIds, hasLength(2));

    enqueueFeed();
    await runner().run();
    expect(notifier.cancelled, containsAll(firstIds));
  });

  test(
    'desktop mode hands reminders to scheduler instead of scheduleDue',
    () async {
      final desktop = _RecordingScheduler(notifier);
      enqueueFeed(planner: [assignment(1, now.add(const Duration(days: 3)))]);

      await runner(desktop: desktop).run();

      expect(notifier.scheduled, isEmpty);
      expect(desktop.last, hasLength(2));
    },
  );

  test('network error leaves state untouched', () async {
    enqueueFeed(conversations: [conversation(1, now)]);
    await runner().run();
    final saved = prefs.getString('notifications.state.42');

    adapter.enqueueError(
      DioExceptionType.connectionError,
      error: const SocketException('down'),
    );
    await runner().run();

    expect(prefs.getString('notifications.state.42'), saved);
    expect(notifier.shown, isEmpty);
  });

  test('expired session notifies once', () async {
    for (var i = 0; i < 2; i++) {
      adapter.enqueueError(
        DioExceptionType.badResponse,
        error: const NeedsLoginException(Service.canvas),
      );
      await runner().run();
    }

    final expired = notifier.shown.where(
      (n) => n.kind == NotificationKind.sessionExpired,
    );
    expect(expired, hasLength(1));
    expect(expired.single.route, '/todo');
  });

  test('needsInteractiveLogin state notifies without fetching', () async {
    session = SessionState.needsInteractiveLogin;

    await runner().run();

    expect(adapter.requests, isEmpty);
    expect(notifier.shown.single.kind, NotificationKind.sessionExpired);
  });

  test('sign out cancels everything and clears state', () async {
    enqueueFeed(conversations: [conversation(1, now)]);
    await runner().run();
    expect(prefs.getString('notifications.state.42'), isNotNull);

    await runner().clearForSignOut(42);

    expect(notifier.cancelAllCount, 1);
    expect(prefs.getString('notifications.state.42'), isNull);
  });

  test('new user after sign-out baselines', () async {
    enqueueFeed(conversations: [conversation(1, now)]);
    await runner().run();
    await runner().clearForSignOut(42);

    userId = 43;
    enqueueFeed(conversations: [conversation(1, now), conversation(2, now)]);
    await runner().run();

    expect(notifier.shown, isEmpty);
  });

  test(
    'turning notifications off cancels due and resets the baseline',
    () async {
      enqueueFeed(planner: [assignment(1, now.add(const Duration(days: 3)))]);
      await runner().run();
      final ids = notifier.scheduled.map((r) => r.id).toList();

      await runner().cancelAllDue();

      expect(notifier.cancelled, containsAll(ids));
      final state = NotificationState.fromJson(
        jsonDecode(prefs.getString('notifications.state.42')!)
            as Map<String, Object?>,
      );
      expect(state.baselined, isFalse);
      expect(state.scheduledDueIds, isEmpty);
    },
  );
}

class _RecordingScheduler extends DesktopReminderScheduler {
  _RecordingScheduler(super.notifier);

  List<Object?>? last;

  @override
  void replaceAll(reminders, l10n) => last = reminders;
}
