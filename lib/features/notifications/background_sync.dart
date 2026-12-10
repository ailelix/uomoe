import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/notifications/local_notifier.dart';
import 'package:uomoe/features/notifications/notification_sync_runner.dart';
import 'package:workmanager/workmanager.dart';

/// WorkManager unique name and iOS BGTask identifier. Must match
/// `BGTaskSchedulerPermittedIdentifiers` in `ios/Runner/Info.plist` and the
/// registration in `ios/Runner/AppDelegate.swift`.
const String notificationSyncTask = 'uk.felixchen.uomoe.notificationSync';

/// Shortest period Android WorkManager allows.
const Duration backgroundSyncFrequency = Duration(minutes: 15);

/// Desktop only notifies while running, so background tasks are mobile-only.
bool supportsBackgroundSyncFor(TargetPlatform platform) =>
    platform == TargetPlatform.android || platform == TargetPlatform.iOS;

bool get supportsBackgroundSync =>
    !kIsWeb && supportsBackgroundSyncFor(defaultTargetPlatform);

/// Entry point of the background isolate started by WorkManager / BGTask.
@pragma('vm:entry-point')
void notificationBackgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      final prefs = await SharedPreferences.getInstance();
      final core = await UomoeCore.createHeadless();
      await NotificationSyncRunner(
        prefs: prefs,
        sessionState: () => core.canvasAuth.state,
        userId: () => core.canvasAuth.userId,
        feed: core.canvas.notificationFeed,
        notifier: FlutterLocalNotifier(),
      ).run();
    } catch (_) {
      // Swallowed: the next period retries.
    }
    // Always report success so the OS does not back off the schedule.
    return true;
  });
}

Future<void>? _initialized;

/// Registers or cancels the periodic background check. No-op on desktop.
Future<void> setBackgroundSyncEnabled(bool enabled) async {
  if (!supportsBackgroundSync) return;
  await (_initialized ??= Workmanager().initialize(
    notificationBackgroundDispatcher,
  ));
  if (enabled) {
    await Workmanager().registerPeriodicTask(
      notificationSyncTask,
      notificationSyncTask,
      frequency: backgroundSyncFrequency,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } else {
    await Workmanager().cancelByUniqueName(notificationSyncTask);
  }
}
