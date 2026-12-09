import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/github_release_client.dart';
import 'package:uomoe/core/update/update_policy.dart';
import 'package:uomoe/features/update/update_checker.dart';
import 'package:uomoe/features/update/update_providers.dart';

import '../../support/fake_http_adapter.dart';

String _releasePayload(String tag) => jsonEncode({
  'tag_name': tag,
  'html_url': 'https://github.com/ailelix/uomoe/releases/tag/$tag',
  'body_html': '<p>Notes for $tag</p>',
  'assets': const <Object?>[],
});

Future<AppSettingsState> _settingsWith({
  bool autoCheck = true,
  String? skippedVersion,
  String? dismissedDate,
}) async {
  SharedPreferences.setMockInitialValues({
    AppSettings.keyUpdateAutoCheck: autoCheck,
    'update.skippedVersion': ?skippedVersion,
    'update.dismissedDate': ?dismissedDate,
  });
  final prefs = await SharedPreferences.getInstance();
  return AppSettingsState.fromSettings(AppSettings(prefs));
}

void main() {
  group('checkForUpdate', () {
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

    test('auto with autoCheck off returns UpdateSuppressed without requesting', () async {
      final settings = await _settingsWith(autoCheck: false);

      final outcome = await checkForUpdate(
        client: client,
        current: const AppSemver(1, 1, 2),
        settings: settings,
        trigger: UpdateCheckTrigger.auto,
      );

      expect(outcome, isA<UpdateSuppressed>());
      expect(adapter.requests, isEmpty);
    });

    test('returns UpdateAvailable when newer version exists', () async {
      final settings = await _settingsWith();
      adapter.enqueue(FakeResponse(200, body: _releasePayload('v1.2.0')));

      final outcome = await checkForUpdate(
        client: client,
        current: const AppSemver(1, 1, 2),
        settings: settings,
        trigger: UpdateCheckTrigger.auto,
      );

      expect(
        outcome,
        isA<UpdateAvailable>().having(
          (o) => o.release.tagName,
          'tagName',
          'v1.2.0',
        ),
      );
    });

    test('returns UpToDate when latest equals current', () async {
      final settings = await _settingsWith();
      adapter.enqueue(FakeResponse(200, body: _releasePayload('v1.1.2')));

      final outcome = await checkForUpdate(
        client: client,
        current: const AppSemver(1, 1, 2),
        settings: settings,
        trigger: UpdateCheckTrigger.auto,
      );

      expect(outcome, isA<UpToDate>());
    });

    test('returns UpdateSuppressed when version was skipped', () async {
      final settings = await _settingsWith(skippedVersion: '1.2.0');
      adapter.enqueue(FakeResponse(200, body: _releasePayload('v1.2.0')));

      final outcome = await checkForUpdate(
        client: client,
        current: const AppSemver(1, 1, 2),
        settings: settings,
        trigger: UpdateCheckTrigger.auto,
      );

      expect(outcome, isA<UpdateSuppressed>());
    });

    test('returns UpdateCheckFailed on HTTP 403', () async {
      final settings = await _settingsWith();
      adapter.enqueue(const FakeResponse(403, body: '{"message":"rate limit"}'));

      final outcome = await checkForUpdate(
        client: client,
        current: const AppSemver(1, 1, 2),
        settings: settings,
        trigger: UpdateCheckTrigger.auto,
      );

      expect(outcome, isA<UpdateCheckFailed>());
    });
  });

  group('runLaunchUpdateCheck', () {
    late FakeHttpAdapter adapter;
    late GithubReleaseClient client;
    late SharedPreferences prefs;

    setUp(() async {
      resetLaunchUpdateCheckForTesting();
      adapter = FakeHttpAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      client = GithubReleaseClient(
        dio: dio,
        repositoryUrl: Uri.parse('https://github.com/ailelix/uomoe'),
      );
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    tearDown(resetLaunchUpdateCheckForTesting);

    Future<void> pumpHost(
      WidgetTester tester,
      void Function(BuildContext, WidgetRef) onReady,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            githubReleaseClientProvider.overrideWithValue(client),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  onReady(context, ref);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('launch check runs once per process', (tester) async {
      adapter.enqueue(FakeResponse(200, body: _releasePayload('v1.0.0')));
      late BuildContext capturedContext;
      late WidgetRef capturedRef;

      await pumpHost(tester, (context, ref) {
        capturedContext = context;
        capturedRef = ref;
      });

      unawaited(runLaunchUpdateCheck(capturedContext, capturedRef));
      await tester.pumpAndSettle();
      unawaited(runLaunchUpdateCheck(capturedContext, capturedRef));
      await tester.pumpAndSettle();

      expect(adapter.requests, hasLength(1));
    });

    testWidgets('auto check failure shows nothing', (tester) async {
      adapter.enqueue(const FakeResponse(403, body: '{"message":"rate limit"}'));
      late BuildContext capturedContext;
      late WidgetRef capturedRef;

      await pumpHost(tester, (context, ref) {
        capturedContext = context;
        capturedRef = ref;
      });

      unawaited(runLaunchUpdateCheck(capturedContext, capturedRef));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
