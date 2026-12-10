import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/router.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/notifications/background_sync.dart';
import 'package:uomoe/features/notifications/desktop_reminder_scheduler.dart';
import 'package:uomoe/features/notifications/local_notifier.dart';
import 'package:uomoe/features/notifications/notification_sync_runner.dart';

/// How often desktop checks while uomoe is running.
const Duration desktopSyncInterval = Duration(minutes: 5);

/// Drives notification checks inside the running app: master switch, Canvas
/// session changes, app resume (window focus on desktop), the desktop timer
/// and notification taps.
class NotificationController {
  NotificationController({
    required this._notifier,
    required this._runner,
    required this._navigate,
    required this._desktop,
    Future<void> Function(bool enabled)? setBackgroundSync,
  }) : _setBackgroundSync = setBackgroundSync ?? setBackgroundSyncEnabled;

  final LocalNotifier _notifier;
  final SyncRunner _runner;
  final void Function(String route) _navigate;
  final bool _desktop;
  final Future<void> Function(bool enabled) _setBackgroundSync;

  bool _started = false;
  bool _enabled = false;
  int? _userId;
  Timer? _timer;
  Future<void>? _inFlight;
  StreamSubscription<String>? _taps;

  /// Called once the main shell is showing, so the startup redirect has
  /// finished and a launch-from-notification route can be opened safely.
  Future<void> start({required bool enabled, required int? userId}) async {
    if (_started) return;
    _started = true;
    _userId = userId;
    await _notifier.init();
    _taps = _notifier.taps.listen(_navigate);
    final launch = await _notifier.launchRoute();
    if (launch != null) _navigate(launch);

    _enabled = enabled;
    await _setBackgroundSync(enabled);
    if (enabled) {
      _startTimer();
      await sync();
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (!_started || enabled == _enabled) return;
    _enabled = enabled;
    await _setBackgroundSync(enabled);
    if (enabled) {
      _startTimer();
      await sync();
    } else {
      _timer?.cancel();
      _timer = null;
      // A run that started before the switch flipped would otherwise
      // reschedule what is about to be cancelled.
      await _settled();
      await _runner.cancelAllDue();
    }
  }

  Future<void> onSessionChanged(SessionState state, int? userId) async {
    if (!_started) return;
    if (state == SessionState.signedOut) {
      final previous = _userId;
      _userId = null;
      if (previous != null) {
        await _settled();
        await _runner.clearForSignOut(previous);
      }
      return;
    }
    if (state == SessionState.signedIn && userId != null && userId != _userId) {
      // Re-login after an expiry can be a different account.
      final previous = _userId;
      _userId = userId;
      if (previous != null) {
        await _settled();
        await _runner.clearForSignOut(previous);
      }
      if (_enabled) await sync();
    }
  }

  /// A per-kind switch or the reminder lead times changed: reschedule now
  /// instead of at the next periodic check.
  Future<void> onPrefsChanged() async {
    if (_started && _enabled) await sync();
  }

  Future<void> onResumed() async {
    if (_started && _enabled) await sync();
  }

  /// Runs one check; concurrent callers share the in-flight run.
  Future<void> sync() {
    return _inFlight ??= _runner.run().whenComplete(() => _inFlight = null);
  }

  /// Waits for the in-flight run, if any, to finish.
  Future<void> _settled() async {
    final pending = _inFlight;
    if (pending != null) await pending;
  }

  void _startTimer() {
    if (!_desktop) return;
    _timer?.cancel();
    _timer = Timer.periodic(desktopSyncInterval, (_) => unawaited(sync()));
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_taps?.cancel());
  }
}

bool get _isDesktop =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// The OS notification surface; overridden with a fake in tests.
final localNotifierProvider = Provider<LocalNotifier>(
  (ref) => FlutterLocalNotifier(),
);

/// Signed-in Canvas user id, read lazily (it changes on sign-in/out).
final notificationUserIdProvider = Provider<int? Function()>((ref) {
  final auth = ref.watch(canvasAuthProvider);
  return () => auth.userId;
});

final notificationControllerProvider = Provider<NotificationController>((ref) {
  final auth = ref.watch(canvasAuthProvider);
  final userId = ref.watch(notificationUserIdProvider);
  final notifier = ref.watch(localNotifierProvider);
  final desktopScheduler = _isDesktop
      ? DesktopReminderScheduler(notifier)
      : null;
  final controller = NotificationController(
    notifier: notifier,
    runner: NotificationSyncRunner(
      prefs: ref.watch(sharedPreferencesProvider),
      sessionState: () => auth.state,
      userId: userId,
      feed: ref.watch(canvasClientProvider).notificationFeed,
      notifier: notifier,
      desktopScheduler: desktopScheduler,
    ),
    navigate: (route) => ref.read(routerProvider).go(route),
    desktop: desktopScheduler != null,
  );

  ref.listen(
    appSettingsProvider.select((s) => s.notificationsEnabled),
    (_, enabled) => unawaited(controller.setEnabled(enabled)),
  );
  ref.listen(
    appSettingsProvider.select(
      (s) => (
        s.notifyDue,
        s.notifyInbox,
        s.notifyAnnouncements,
        // Sorted so equal sets compare equal.
        (s.dueLeads.map((l) => l.index).toList()..sort()).join(','),
      ),
    ),
    (_, _) => unawaited(controller.onPrefsChanged()),
  );
  ref.listen(canvasSessionProvider, (_, next) {
    final state = next.value;
    if (state != null) {
      unawaited(controller.onSessionChanged(state, userId()));
    }
  });
  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(controller.onResumed()),
  );

  ref.onDispose(() {
    lifecycle.dispose();
    desktopScheduler?.dispose();
    controller.dispose();
  });
  return controller;
});
