import 'dart:convert';
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_ordering.dart';
import 'package:uomoe/features/notifications/desktop_reminder_scheduler.dart';
import 'package:uomoe/features/notifications/local_notifier.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_sync.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

/// Planner range checked for due reminders.
const Duration plannerLookahead = Duration(days: 14);

/// How far back announcements are fetched.
const Duration announcementLookback = Duration(days: 30);

/// What the app and background tasks need from a sync runner.
abstract interface class SyncRunner {
  /// One full check. Never throws: failures are retried on the next run.
  Future<void> run();

  /// Cancels every notification and forgets [userId]'s state.
  Future<void> clearForSignOut(int userId);

  /// Called when the master switch is turned off: cancels due reminders and
  /// resets the baseline so turning it back on does not replay old messages.
  Future<void> cancelAllDue();
}

/// Glues settings, Canvas session, network, stored state and the OS
/// notification surface around [computeSync].
class NotificationSyncRunner implements SyncRunner {
  NotificationSyncRunner({
    required SharedPreferences prefs,
    required SessionState Function() sessionState,
    required int? Function() userId,
    required NotificationFeedApi feed,
    required LocalNotifier notifier,
    DesktopReminderScheduler? desktopScheduler,
    DateTime Function()? clock,
    Locale Function()? systemLocale,
  }) : _prefs = prefs,
       _sessionState = sessionState,
       _userId = userId,
       _feed = feed,
       _notifier = notifier,
       _desktop = desktopScheduler,
       _clock = clock ?? DateTime.now,
       _systemLocale =
           systemLocale ?? (() => PlatformDispatcher.instance.locale);

  final SharedPreferences _prefs;
  final SessionState Function() _sessionState;
  final int? Function() _userId;
  final NotificationFeedApi _feed;
  final LocalNotifier _notifier;
  final DesktopReminderScheduler? _desktop;
  final DateTime Function() _clock;
  final Locale Function() _systemLocale;

  static String stateKey(int userId) => 'notifications.state.$userId';

  @override
  Future<void> run() async {
    // Another isolate (background task or UI) may have written since this
    // instance's cache was filled.
    await _prefs.reload();
    final settings = AppSettings(_prefs);
    if (!settings.notificationsEnabled) return;

    final uid = _userId();
    final session = _sessionState();
    if (uid == null || session == SessionState.signedOut) return;

    final previous = _load(uid);
    final l10n = notificationL10n(settings.locale, _systemLocale());
    if (session == SessionState.needsInteractiveLogin) {
      await _notifyExpired(uid, previous, l10n);
      return;
    }

    final now = _clock();
    final SyncInput input;
    try {
      input = await _fetch(settings, now);
    } on NeedsLoginException {
      await _notifyExpired(uid, previous, l10n);
      return;
    } catch (_) {
      return;
    }

    final result = computeSync(
      previous: previous,
      input: input,
      prefs: NotificationPrefs(
        notifyDue: settings.notifyDue,
        notifyInbox: settings.notifyInbox,
        notifyAnnouncements: settings.notifyAnnouncements,
        dueLeads: settings.dueLeads,
      ),
      now: now,
    );

    for (final n in result.toShow) {
      await _notifier.show(n, notificationText(l10n, n.kind, n.content), l10n);
    }
    await _replaceReminders(previous.scheduledDueIds, result.reminders, l10n);
    await _save(uid, result.next);
  }

  Future<SyncInput> _fetch(AppSettings settings, DateTime now) async {
    final courses = await _feed.activeCourses();
    final favorites = await _feed.favoriteCourseIds();
    final visible = orderedVisibleCourses(
      all: courses,
      favoriteIds: favorites,
      overrides: settings.courseOverrides,
    );
    final planner = await _feed.plannerItems(
      start: now,
      end: now.add(plannerLookahead),
    );
    final conversations = await _feed.inboxConversations();
    final announcements = await _feed.announcements([
      for (final c in visible) c.id,
    ], since: now.subtract(announcementLookback));
    return SyncInput(
      planner: planner,
      conversations: conversations,
      announcements: announcements,
      courseNamesById: {for (final c in courses) c.id: c.name},
    );
  }

  Future<void> _replaceReminders(
    List<int> previousIds,
    List<DueReminder> reminders,
    AppLocalizations l10n,
  ) async {
    final desktop = _desktop;
    if (desktop != null) {
      desktop.replaceAll([
        for (final r in reminders)
          (r, notificationText(l10n, NotificationKind.due, r.content)),
      ], l10n);
      return;
    }
    await _notifier.cancel(previousIds);
    for (final r in reminders) {
      await _notifier.scheduleDue(
        r,
        notificationText(l10n, NotificationKind.due, r.content),
        l10n,
      );
    }
  }

  Future<void> _notifyExpired(
    int uid,
    NotificationState state,
    AppLocalizations l10n,
  ) async {
    if (state.expiredNotified) return;
    const content = NotificationContent(title: '');
    await _notifier.show(
      AppNotification(
        id: notificationId(NotificationKind.sessionExpired, 0),
        kind: NotificationKind.sessionExpired,
        route: '/todo',
        content: content,
      ),
      notificationText(l10n, NotificationKind.sessionExpired, content),
      l10n,
    );
    await _save(uid, state.copyWith(expiredNotified: true));
  }

  @override
  Future<void> clearForSignOut(int userId) async {
    final settings = AppSettings(_prefs);
    _desktop?.replaceAll(
      const [],
      notificationL10n(settings.locale, _systemLocale()),
    );
    await _notifier.cancelAll();
    await _prefs.remove(stateKey(userId));
  }

  @override
  Future<void> cancelAllDue() async {
    final settings = AppSettings(_prefs);
    _desktop?.replaceAll(
      const [],
      notificationL10n(settings.locale, _systemLocale()),
    );
    final uid = _userId();
    if (uid == null) return;
    final state = _load(uid);
    await _notifier.cancel(state.scheduledDueIds);
    await _save(
      uid,
      state.copyWith(baselined: false, scheduledDueIds: const []),
    );
  }

  NotificationState _load(int uid) {
    final raw = _prefs.getString(stateKey(uid));
    if (raw == null) return const NotificationState.empty();
    try {
      return NotificationState.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return const NotificationState.empty();
    }
  }

  Future<void> _save(int uid, NotificationState state) =>
      _prefs.setString(stateKey(uid), jsonEncode(state.toJson()));
}
