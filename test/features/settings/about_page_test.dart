import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app_info.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/update/github_release_client.dart';
import 'package:uomoe/core/update/release_info.dart';
import 'package:uomoe/features/settings/about_page.dart';
import 'package:uomoe/features/update/update_providers.dart';
import 'package:uomoe/shared/app_logo.dart';

import '../../support/fake_http_adapter.dart';

String _releaseJson(String tagName) => jsonEncode({
  'tag_name': tagName,
  'html_url': 'https://github.com/ailelix/uomoe/releases/tag/$tagName',
  'body_html': '<p>Notes for $tagName</p>',
  'assets': const <Object?>[],
});

Future<void> _pumpAbout(
  WidgetTester tester, {
  required ReleaseInfo? Function() notesBuilder,
  GithubReleaseClient? client,
  Map<String, Object> initialPrefs = const {},
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentReleaseNotesProvider.overrideWith((ref) async => notesBuilder()),
        if (client != null)
          githubReleaseClientProvider.overrideWithValue(client),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'About page shows repo link, release notes between source and developers, '
    'and no disclaimer or licenses entry',
    (tester) async {
      final notes = ReleaseInfo(
        tagName: 'v$currentAppSemver',
        version: currentAppSemver,
        htmlUrl: Uri.parse(
          'https://github.com/ailelix/uomoe/releases/tag/v$currentAppSemver',
        ),
        bodyHtml: '<p>Hello notes</p>',
        assets: const [],
      );

      await _pumpAbout(tester, notesBuilder: () => notes);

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

      final notesFinder = find.textContaining('Hello notes', findRichText: true);
      expect(notesFinder, findsOneWidget);
      final sourceY = tester.getTopLeft(find.text('源代码')).dy;
      final notesY = tester.getTopLeft(notesFinder).dy;
      final devY = tester.getTopLeft(find.text('开发者')).dy;
      expect(notesY, greaterThan(sourceY));
      expect(notesY, lessThan(devY));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('About page shows fallback when release notes are null or fail', (
    tester,
  ) async {
    await _pumpAbout(tester, notesBuilder: () => null);
    expect(find.text('无法加载更新说明'), findsOneWidget);

    await _pumpAbout(tester, notesBuilder: () => throw Exception('boom'));
    expect(find.text('无法加载更新说明'), findsOneWidget);
  });

  group('Manual check for updates on About page', () {
    late FakeHttpAdapter adapter;
    late GithubReleaseClient client;

    setUp(() {
      adapter = FakeHttpAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      client = GithubReleaseClient(
        dio: dio,
        repositoryUrl: Uri.parse('https://github.com/ailelix/uomoe'),
      );
    });

    testWidgets('shows up-to-date SnackBar when version matches current', (
      tester,
    ) async {
      adapter.enqueue(
        FakeResponse(200, body: _releaseJson('v$currentAppSemver')),
      );
      await _pumpAbout(tester, notesBuilder: () => null, client: client);

      await tester.tap(find.text('检查更新'));
      await tester.pumpAndSettle();

      expect(find.text('已是最新版本'), findsOneWidget);
    });

    testWidgets(
      'shows update dialog on newer version even if autoCheck off and skipped',
      (tester) async {
        adapter.enqueue(FakeResponse(200, body: _releaseJson('v9.9.9')));
        await _pumpAbout(
          tester,
          notesBuilder: () => null,
          client: client,
          initialPrefs: {
            AppSettings.keyUpdateAutoCheck: false,
            AppSettings.keyUpdateSkippedVersion: '9.9.9',
          },
        );

        await tester.tap(find.text('检查更新'));
        await tester.pumpAndSettle();

        expect(find.text('发现新版本 9.9.9'), findsOneWidget);
      },
    );

    testWidgets('shows failure SnackBar when check fails', (tester) async {
      adapter.enqueue(const FakeResponse(500, body: 'server error'));
      await _pumpAbout(tester, notesBuilder: () => null, client: client);

      await tester.tap(find.text('检查更新'));
      await tester.pumpAndSettle();

      expect(find.text('检查更新失败'), findsOneWidget);
    });
  });
}
