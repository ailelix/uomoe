import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/notifications/desktop_reminder_scheduler.dart';
import 'package:uomoe/features/notifications/notification_model.dart';

import 'fake_local_notifier.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  const text = (title: 't', body: 'b');

  DueReminder reminder(int id, DateTime fireAt) => DueReminder(
    id: id,
    fireAt: fireAt,
    route: '/todo',
    content: const NotificationContent(title: 't', lead: DueLead.oneHour),
  );

  test('fires at fireAt', () {
    fakeAsync((async) {
      final notifier = FakeLocalNotifier();
      final start = DateTime.utc(2026, 12, 10, 12);
      final scheduler = DesktopReminderScheduler(
        notifier,
        clock: () => start.add(async.elapsed),
      );

      scheduler.replaceAll([
        (reminder(1, start.add(const Duration(minutes: 10))), text),
      ], l10n);

      async.elapse(const Duration(minutes: 9));
      expect(notifier.shown, isEmpty);
      async.elapse(const Duration(minutes: 2));
      expect(notifier.shown.single.id, 1);
      expect(notifier.shown.single.kind, NotificationKind.due);
      expect(notifier.shown.single.route, '/todo');
    });
  });

  test('replaceAll cancels previous timers', () {
    fakeAsync((async) {
      final notifier = FakeLocalNotifier();
      final start = DateTime.utc(2026, 12, 10, 12);
      final scheduler = DesktopReminderScheduler(
        notifier,
        clock: () => start.add(async.elapsed),
      );

      scheduler.replaceAll([
        (reminder(1, start.add(const Duration(minutes: 10))), text),
      ], l10n);
      scheduler.replaceAll([
        (reminder(2, start.add(const Duration(minutes: 10))), text),
      ], l10n);

      async.elapse(const Duration(minutes: 11));
      expect(notifier.shown.map((n) => n.id), [2]);
    });
  });

  test('past fireAt is dropped', () {
    fakeAsync((async) {
      final notifier = FakeLocalNotifier();
      final start = DateTime.utc(2026, 12, 10, 12);
      final scheduler = DesktopReminderScheduler(notifier, clock: () => start);

      scheduler.replaceAll([
        (reminder(1, start.subtract(const Duration(minutes: 1))), text),
      ], l10n);

      async.elapse(const Duration(hours: 1));
      expect(notifier.shown, isEmpty);
    });
  });

  test('dispose cancels timers', () {
    fakeAsync((async) {
      final notifier = FakeLocalNotifier();
      final start = DateTime.utc(2026, 12, 10, 12);
      final scheduler = DesktopReminderScheduler(notifier, clock: () => start);

      scheduler.replaceAll([
        (reminder(1, start.add(const Duration(minutes: 10))), text),
      ], l10n);
      scheduler.dispose();

      async.elapse(const Duration(hours: 1));
      expect(notifier.shown, isEmpty);
    });
  });
}
