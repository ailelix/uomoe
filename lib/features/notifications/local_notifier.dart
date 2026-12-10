import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

/// The OS notification surface, behind an interface so sync logic and UI can
/// be tested without a platform.
abstract interface class LocalNotifier {
  /// Sets up the plugin. Safe to call more than once.
  Future<void> init();

  /// Asks for permission to post notifications; `true` where none is needed.
  Future<bool> requestPermission();

  Future<void> show(
    AppNotification n,
    NotificationText text,
    AppLocalizations l10n,
  );

  /// Has the OS post [r] at [DueReminder.fireAt], even if the app is closed.
  /// Mobile only; desktop uses `DesktopReminderScheduler`.
  Future<void> scheduleDue(
    DueReminder r,
    NotificationText text,
    AppLocalizations l10n,
  );

  Future<void> cancel(Iterable<int> ids);

  Future<void> cancelAll();

  /// Routes of notifications tapped while the app is running.
  Stream<String> get taps;

  /// Route of the notification that launched the app, if any.
  Future<String?> launchRoute();
}

/// `uk.felixchen.uomoe` toast identity for unpackaged (portable) Windows
/// builds. Must never change, or Windows treats it as a different app.
const String windowsNotificationGuid = '5b1f6a3e-8c2d-4f7a-9e1b-3d6c0a4b7e92';

/// [LocalNotifier] backed by `flutter_local_notifications`.
class FlutterLocalNotifier implements LocalNotifier {
  FlutterLocalNotifier([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String> _taps = StreamController.broadcast();
  Future<void>? _init;

  @override
  Future<void> init() => _init ??= _initialize();

  Future<void> _initialize() async {
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings(
          '@drawable/ic_launcher_monochrome',
        ),
        iOS: darwin,
        macOS: darwin,
        linux: LinuxInitializationSettings(
          defaultActionName: 'Open',
          defaultIcon: ThemeLinuxIcon('uk.felixchen.uomoe'),
        ),
        windows: const WindowsInitializationSettings(
          appName: 'uomoe',
          appUserModelId: 'uk.felixchen.uomoe',
          guid: windowsNotificationGuid,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (route != null && route.isNotEmpty) _taps.add(route);
      },
    );
  }

  @override
  Future<bool> requestPermission() async {
    await init();
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      default:
        return true;
    }
  }

  @override
  Future<void> show(
    AppNotification n,
    NotificationText text,
    AppLocalizations l10n,
  ) async {
    await init();
    await _plugin.show(
      id: n.id,
      title: text.title,
      body: text.body,
      notificationDetails: _details(n.kind, text, l10n),
      payload: n.route,
    );
  }

  @override
  Future<void> scheduleDue(
    DueReminder r,
    NotificationText text,
    AppLocalizations l10n,
  ) async {
    await init();
    // An absolute instant, so UTC is exact regardless of the device zone.
    await _plugin.zonedSchedule(
      id: r.id,
      scheduledDate: tz.TZDateTime.from(r.fireAt, tz.UTC),
      notificationDetails: _details(NotificationKind.due, text, l10n),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: text.title,
      body: text.body,
      payload: r.route,
    );
  }

  @override
  Future<void> cancel(Iterable<int> ids) async {
    await init();
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> launchRoute() async {
    await init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    final route = details.notificationResponse?.payload;
    return route == null || route.isEmpty ? null : route;
  }

  NotificationDetails _details(
    NotificationKind kind,
    NotificationText text,
    AppLocalizations l10n,
  ) {
    final (channelId, channelName) = switch (kind) {
      NotificationKind.due => ('due', l10n.notificationChannelDue),
      NotificationKind.inbox => ('inbox', l10n.notificationChannelInbox),
      NotificationKind.announcement => (
        'announcements',
        l10n.notificationChannelAnnouncements,
      ),
      NotificationKind.sessionExpired => (
        'account',
        l10n.notificationChannelAccount,
      ),
    };
    final isInbox = kind == NotificationKind.inbox;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(text.body),
        // Private: the lock screen shows only "uomoe" with contents hidden.
        visibility: isInbox
            ? NotificationVisibility.private
            : NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(threadIdentifier: channelId),
      macOS: DarwinNotificationDetails(threadIdentifier: channelId),
    );
  }
}
