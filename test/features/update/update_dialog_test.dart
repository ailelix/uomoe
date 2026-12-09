import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/release_info.dart';
import 'package:uomoe/core/update/update_policy.dart';
import 'package:uomoe/features/update/update_dialog.dart';

ReleaseInfo _sampleRelease({String bodyHtml = '<p>Bug fixes</p>'}) =>
    ReleaseInfo(
      tagName: 'v1.2.0',
      version: const AppSemver(1, 2, 0),
      htmlUrl: Uri.parse('https://github.com/ailelix/uomoe/releases/tag/v1.2.0'),
      bodyHtml: bodyHtml,
      assets: const [],
    );

Future<ProviderContainer> _pumpDialog(
  WidgetTester tester, {
  ReleaseInfo? release,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => FilledButton(
              onPressed: () =>
                  showUpdateDialog(context, ref, release ?? _sampleRelease()),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('skip button records updateSkippedVersion', (tester) async {
    final container = await _pumpDialog(tester);

    await tester.tap(find.text('此版本不再提醒'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).updateSkippedVersion, '1.2.0');
  });

  testWidgets('close button records today as updateDismissedDate', (
    tester,
  ) async {
    final container = await _pumpDialog(tester);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(
      container.read(appSettingsProvider).updateDismissedDate,
      localDateKey(DateTime.now()),
    );
  });

  testWidgets('tapping outside barrier records today as updateDismissedDate', (
    tester,
  ) async {
    final container = await _pumpDialog(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(
      container.read(appSettingsProvider).updateDismissedDate,
      localDateKey(DateTime.now()),
    );
  });

  testWidgets('shows Update on Android and Go to download on Linux', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await _pumpDialog(tester);
    expect(find.text('更新'), findsOneWidget);
    expect(find.text('前往下载'), findsNothing);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await _pumpDialog(tester);
    expect(find.text('前往下载'), findsOneWidget);
    expect(find.text('更新'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('dialog shows placeholder when notes empty', (tester) async {
    await _pumpDialog(tester, release: _sampleRelease(bodyHtml: ''));
    expect(find.text('该版本暂未填写更新说明。'), findsOneWidget);
  });
}
