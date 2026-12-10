import 'dart:async';

import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/notifications/local_notifier.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

/// Fires due reminders from in-process timers on desktop, where uomoe only
/// notifies while running and portable Windows builds cannot cancel OS
/// scheduled notifications.
class DesktopReminderScheduler {
  DesktopReminderScheduler(this._notifier, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LocalNotifier _notifier;
  final DateTime Function() _clock;
  final List<Timer> _timers = [];

  /// Replaces every pending reminder with [reminders].
  void replaceAll(
    List<(DueReminder, NotificationText)> reminders,
    AppLocalizations l10n,
  ) {
    _cancelTimers();
    final now = _clock();
    for (final (reminder, text) in reminders) {
      final delay = reminder.fireAt.difference(now);
      if (delay.isNegative) continue;
      _timers.add(
        Timer(delay, () {
          unawaited(
            _notifier.show(
              AppNotification(
                id: reminder.id,
                kind: NotificationKind.due,
                route: reminder.route,
                content: reminder.content,
              ),
              text,
              l10n,
            ),
          );
        }),
      );
    }
  }

  void dispose() => _cancelTimers();

  void _cancelTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }
}
