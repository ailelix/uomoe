import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/notifications/notification_controller.dart';

import 'fake_local_notifier.dart';
import 'notification_controller_test.dart' show FakeSyncRunner;

void main() {
  late FakeLocalNotifier notifier;
  late FakeSyncRunner runner;

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    required bool enabled,
  }) async {
    SharedPreferences.setMockInitialValues({
      'disclaimer.acceptedVersion': currentDisclaimerVersion,
      'onboarding.completed': true,
      'notifications.enabled': enabled,
    });
    final prefs = await SharedPreferences.getInstance();
    notifier = FakeLocalNotifier();
    runner = FakeSyncRunner();
    final controller = NotificationController(
      notifier: notifier,
      runner: runner,
      navigate: (_) {},
      desktop: false,
      setBackgroundSync: (_) async {},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          canvasSessionProvider.overrideWithValue(
            const AsyncData(SessionState.signedIn),
          ),
          notificationControllerProvider.overrideWithValue(controller),
          notificationUserIdProvider.overrideWithValue(() => 42),
        ],
        child: const UomoeApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(UomoeApp)));
  }

  testWidgets('shell starts notifications when enabled', (tester) async {
    await pumpApp(tester, enabled: true);

    expect(notifier.initCount, 1);
    expect(runner.runs, 1);
  });

  testWidgets('shell waits until notifications are turned on', (tester) async {
    final container = await pumpApp(tester, enabled: false);
    expect(notifier.initCount, 0);

    await container
        .read(appSettingsProvider.notifier)
        .setNotificationsEnabled(true);
    await tester.pumpAndSettle();

    expect(notifier.initCount, 1);
    expect(runner.runs, 1);
  });
}
