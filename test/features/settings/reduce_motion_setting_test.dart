import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/settings/settings_page.dart';

void main() {
  testWidgets('Reduce motion switch toggles and persists setting', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        canvasSessionProvider.overrideWithValue(
          const AsyncData(SessionState.signedIn),
        ),
        rbSessionProvider.overrideWithValue(
          const AsyncData(SessionState.signedOut),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('zh'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tileFinder = find.widgetWithText(SwitchListTile, '减少动画');
    await tester.scrollUntilVisible(
      tileFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tileFinder, findsOneWidget);
    expect(tester.widget<SwitchListTile>(tileFinder).value, isFalse);
    expect(container.read(appSettingsProvider).reduceMotion, isFalse);

    await tester.ensureVisible(tileFinder);
    await tester.pumpAndSettle();
    await tester.tap(tileFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tileFinder).value, isTrue);
    expect(container.read(appSettingsProvider).reduceMotion, isTrue);
    expect(prefs.getBool('appearance.reduceMotion'), isTrue);
  });
}
