import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/features/notifications/notification_controller.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/settings/notification_settings.dart';

import '../notifications/fake_local_notifier.dart';

void main() {
  late FakeLocalNotifier notifier;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final sharedPrefs = await SharedPreferences.getInstance();
    notifier = FakeLocalNotifier();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sharedPrefs),
          localNotifierProvider.overrideWithValue(notifier),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: NotificationSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(NotificationSettingsSection)),
    );
  }

  Finder switchFor(String title) => find.widgetWithText(SwitchListTile, title);

  testWidgets('permission denied keeps switch off and shows snackbar', (
    tester,
  ) async {
    final container = await pump(tester);
    notifier.permissionResult = false;

    await tester.tap(switchFor('Notifications'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).notificationsEnabled, isFalse);
    expect(
      find.text(
        'Notification permission denied. Enable it in system settings.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('permission granted turns switch on', (tester) async {
    final container = await pump(tester);

    await tester.tap(switchFor('Notifications'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).notificationsEnabled, isTrue);
  });

  testWidgets('turning off does not ask for permission', (tester) async {
    final container = await pump(
      tester,
      prefs: {'notifications.enabled': true},
    );
    notifier.permissionResult = false;

    await tester.tap(switchFor('Notifications'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).notificationsEnabled, isFalse);
  });

  testWidgets('sub-options disabled while master off', (tester) async {
    await pump(tester);

    for (final title in [
      'Due date reminders',
      'New messages',
      'New announcements',
    ]) {
      final tile = tester.widget<SwitchListTile>(switchFor(title));
      expect(tile.onChanged, isNull, reason: title);
    }
    final leads = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Remind me before'),
    );
    expect(leads.enabled, isFalse);
  });

  testWidgets('sub-option toggles save', (tester) async {
    final container = await pump(
      tester,
      prefs: {'notifications.enabled': true},
    );

    await tester.tap(switchFor('New messages'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).notifyInbox, isFalse);
  });

  testWidgets('lead dialog saves selection', (tester) async {
    final container = await pump(
      tester,
      prefs: {'notifications.enabled': true},
    );
    expect(find.text('1 day, 1 hour'), findsOneWidget);

    await tester.tap(find.text('Remind me before'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, '3 hours'));
    await tester.tap(find.widgetWithText(CheckboxListTile, '1 hour'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).dueLeads, {
      DueLead.oneDay,
      DueLead.threeHours,
    });
    expect(find.text('1 day, 3 hours'), findsOneWidget);
  });

  testWidgets('empty lead selection shows Off', (tester) async {
    await pump(
      tester,
      prefs: {
        'notifications.enabled': true,
        'notifications.dueLeads': <String>[],
      },
    );

    expect(find.text('Off'), findsOneWidget);
  });

  testWidgets('desktop shows running-only hint', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await pump(tester);
    expect(
      find.text('Notifications only arrive while uomoe is running'),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('mobile has no running-only hint', (tester) async {
    await pump(tester);
    expect(
      find.text('Notifications only arrive while uomoe is running'),
      findsNothing,
    );
  });
}
