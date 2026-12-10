import 'dart:async';

import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/notifications/local_notifier.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

/// Records every call so tests can assert on what would reach the OS.
class FakeLocalNotifier implements LocalNotifier {
  final List<AppNotification> shown = [];
  final List<NotificationText> shownTexts = [];
  final List<DueReminder> scheduled = [];
  final List<int> cancelled = [];
  int cancelAllCount = 0;
  int initCount = 0;
  bool permissionResult = true;
  String? launch;

  /// Reminder ids whose scheduling throws, like a platform error.
  final Set<int> failScheduleIds = {};
  bool failShow = false;
  final StreamController<String> tapController =
      StreamController<String>.broadcast();

  @override
  Future<void> init() async => initCount++;

  @override
  Future<bool> requestPermission() async => permissionResult;

  @override
  Future<void> show(
    AppNotification n,
    NotificationText text,
    AppLocalizations l10n,
  ) async {
    if (failShow) throw StateError('show failed');
    shown.add(n);
    shownTexts.add(text);
  }

  @override
  Future<void> scheduleDue(
    DueReminder r,
    NotificationText text,
    AppLocalizations l10n,
  ) async {
    if (failScheduleIds.contains(r.id)) throw ArgumentError('past date');
    scheduled.add(r);
  }

  @override
  Future<void> cancel(Iterable<int> ids) async => cancelled.addAll(ids);

  @override
  Future<void> cancelAll() async => cancelAllCount++;

  @override
  Stream<String> get taps => tapController.stream;

  @override
  Future<String?> launchRoute() async => launch;
}
