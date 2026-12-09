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
  testWidgets('Auto-check updates switch defaults to on and persists changes', (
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

    final tileFinder = find.widgetWithText(SwitchListTile, '自动检查更新');
    await tester.scrollUntilVisible(
      tileFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(tileFinder);
    await tester.pumpAndSettle();
    expect(tileFinder, findsOneWidget);
    expect(tester.widget<SwitchListTile>(tileFinder).value, isTrue);
    expect(container.read(appSettingsProvider).updateAutoCheck, isTrue);

    await tester.tap(tileFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tileFinder).value, isFalse);
    expect(container.read(appSettingsProvider).updateAutoCheck, isFalse);
    expect(prefs.getBool('update.autoCheck'), isFalse);
  });
}
