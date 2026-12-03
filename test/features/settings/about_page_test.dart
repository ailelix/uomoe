import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/app_info.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/settings/about_page.dart';
import 'package:uomoe/shared/app_logo.dart';

void main() {
  testWidgets('About page shows repo link and developers, '
      'but no disclaimer or licenses entry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('zh'),
        // Same delegates as the app (see app.dart): material_ui's own Material
        // localizations, not flutter_localizations'.
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('开源许可'), findsNothing);
    expect(find.text('源代码'), findsOneWidget);
    expect(find.text('github.com/ailelix/uomoe'), findsOneWidget);
    expect(find.text('开发者'), findsOneWidget);
    for (final developer in appDevelopers) {
      expect(find.text(developer.name), findsOneWidget);
    }
    expect(find.byType(CircleAvatar), findsNWidgets(appDevelopers.length));
    expect(find.text('免责声明'), findsNothing);
    expect(find.image(const AssetImage(AppLogo.asset)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
