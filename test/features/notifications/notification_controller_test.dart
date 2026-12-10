import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/features/notifications/notification_controller.dart';
import 'package:uomoe/features/notifications/notification_sync_runner.dart';

import 'fake_local_notifier.dart';

class FakeSyncRunner implements SyncRunner {
  final List<String> events = [];
  int runs = 0;
  int cancelDue = 0;
  final List<int> cleared = [];
  Completer<void>? gate;

  @override
  Future<void> run() async {
    runs++;
    events.add('run-start');
    await gate?.future;
    events.add('run-end');
  }

  @override
  Future<void> clearForSignOut(int userId) async {
    events.add('clear-$userId');
    cleared.add(userId);
  }

  @override
  Future<void> cancelAllDue() async {
    events.add('cancel-due');
    cancelDue++;
  }
}

void main() {
  late FakeLocalNotifier notifier;
  late FakeSyncRunner runner;
  late List<String> routes;
  late List<bool> background;

  setUp(() {
    notifier = FakeLocalNotifier();
    runner = FakeSyncRunner();
    routes = [];
    background = [];
  });

  NotificationController controller({bool desktop = false}) =>
      NotificationController(
        notifier: notifier,
        runner: runner,
        navigate: routes.add,
        desktop: desktop,
        setBackgroundSync: (enabled) async => background.add(enabled),
      );

  test('toggle on runs sync, toggle off cancels due', () async {
    final c = controller();
    await c.start(enabled: false, userId: 1);
    expect(runner.runs, 0);
    expect(background, [false]);

    await c.setEnabled(true);
    expect(runner.runs, 1);
    expect(background, [false, true]);

    await c.setEnabled(false);
    expect(runner.cancelDue, 1);
    expect(background, [false, true, false]);
  });

  test('sign out clears previous user', () async {
    final c = controller();
    await c.start(enabled: true, userId: 7);

    await c.onSessionChanged(SessionState.signedOut, null);

    expect(runner.cleared, [7]);
  });

  test('signing in syncs for the new user', () async {
    final c = controller();
    await c.start(enabled: true, userId: null);
    final before = runner.runs;

    await c.onSessionChanged(SessionState.signedIn, 8);

    expect(runner.runs, before + 1);
  });

  test('tap navigates to route', () async {
    final c = controller();
    await c.start(enabled: true, userId: 1);

    notifier.tapController.add('/messages/conversations/7');
    await Future<void>.delayed(Duration.zero);

    expect(routes, ['/messages/conversations/7']);
  });

  test('launch route is applied on start', () async {
    notifier.launch = '/courses/5/announcements/9';

    await controller().start(enabled: false, userId: 1);

    expect(routes, ['/courses/5/announcements/9']);
  });

  test('resume syncs only when enabled', () async {
    final c = controller();
    await c.start(enabled: false, userId: 1);
    await c.onResumed();
    expect(runner.runs, 0);

    await c.setEnabled(true);
    await c.onResumed();
    expect(runner.runs, 2);
  });

  test('desktop timer runs every 5 minutes', () {
    fakeAsync((async) {
      final c = controller(desktop: true);
      c.start(enabled: true, userId: 1);
      async.flushMicrotasks();
      expect(runner.runs, 1);

      async.elapse(const Duration(minutes: 5));
      expect(runner.runs, 2);
      async.elapse(const Duration(minutes: 10));
      expect(runner.runs, 4);

      c.setEnabled(false);
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 10));
      expect(runner.runs, 4);
      c.dispose();
    });
  });

  test('no timer on mobile', () {
    fakeAsync((async) {
      final c = controller();
      c.start(enabled: true, userId: 1);
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 30));
      expect(runner.runs, 1);
      c.dispose();
    });
  });

  test('overlapping runs collapse to one', () async {
    final c = controller();
    await c.start(enabled: false, userId: 1);
    await c.setEnabled(true);
    runner.gate = Completer<void>();

    final a = c.sync();
    final b = c.sync();
    runner.gate!.complete();
    await Future.wait([a, b]);

    expect(runner.runs, 2); // one from setEnabled, one collapsed pair
  });

  test('start is idempotent', () async {
    final c = controller();
    await c.start(enabled: true, userId: 1);
    await c.start(enabled: true, userId: 1);

    expect(notifier.initCount, 1);
    expect(runner.runs, 1);
  });
  test('turning off waits for an in-flight run before cancelling', () async {
    final c = controller();
    await c.start(enabled: true, userId: 1);
    runner.events.clear();
    runner.gate = Completer<void>();

    final pending = c.sync();
    final off = c.setEnabled(false);
    await Future<void>.delayed(Duration.zero);
    runner.gate!.complete();
    await Future.wait([pending, off]);

    expect(runner.events, ['run-start', 'run-end', 'cancel-due']);
  });

  test('sign out waits for an in-flight run before clearing', () async {
    final c = controller();
    await c.start(enabled: true, userId: 1);
    runner.events.clear();
    runner.gate = Completer<void>();

    final pending = c.sync();
    final out = c.onSessionChanged(SessionState.signedOut, null);
    await Future<void>.delayed(Duration.zero);
    runner.gate!.complete();
    await Future.wait([pending, out]);

    expect(runner.events, ['run-start', 'run-end', 'clear-1']);
  });

  test('preference changes resync only when enabled', () async {
    final c = controller();
    await c.start(enabled: false, userId: 1);
    await c.onPrefsChanged();
    expect(runner.runs, 0);

    await c.setEnabled(true);
    await c.onPrefsChanged();
    expect(runner.runs, 2);
  });

  test('signing in as another user clears the previous one', () async {
    final c = controller();
    await c.start(enabled: true, userId: 1);

    await c.onSessionChanged(SessionState.needsInteractiveLogin, 1);
    await c.onSessionChanged(SessionState.signedIn, 2);

    expect(runner.cleared, [1]);
    expect(runner.events.last, 'run-end');
  });
}
