import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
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
import 'package:uomoe/features/update/apk_installer.dart';
import 'package:uomoe/features/update/apk_update_controller.dart';
import 'package:uomoe/features/update/update_dialog.dart';
import 'package:uomoe/features/update/update_providers.dart';

import '../../support/fake_http_adapter.dart';

class _FakeApkInstaller implements ApkInstaller {
  int installCount = 0;

  @override
  Future<List<String>> supportedAbis() async => const ['arm64-v8a'];

  @override
  Future<bool> canInstall() async => true;

  @override
  Future<void> openInstallSettings() async {}

  @override
  Future<void> install(String path) async {
    installCount++;
  }
}

class _HangingDownloadAdapter implements HttpClientAdapter {
  final Completer<void> started = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!started.isCompleted) {
      started.complete();
    }
    final controller = StreamController<Uint8List>();
    controller.add(Uint8List.fromList([1, 2, 3, 4]));
    cancelFuture?.whenComplete(() {
      if (!controller.isClosed) {
        controller.close();
      }
    });
    return ResponseBody(
      controller.stream,
      200,
      headers: {
        Headers.contentLengthHeader: ['1024'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ReleaseInfo _sampleRelease({
  String bodyHtml = '<p>Bug fixes</p>',
  List<ReleaseAsset> assets = const [],
}) => ReleaseInfo(
  tagName: 'v1.2.0',
  version: const AppSemver(1, 2, 0),
  htmlUrl: Uri.parse('https://github.com/ailelix/uomoe/releases/tag/v1.2.0'),
  bodyHtml: bodyHtml,
  assets: assets,
);

Future<ProviderContainer> _pumpDialog(
  WidgetTester tester, {
  ReleaseInfo? release,
  List<dynamic> extraOverrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...extraOverrides,
    ],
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

  testWidgets('Go to download also records today as updateDismissedDate', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = await _pumpDialog(tester);

    await tester.tap(find.text('前往下载'));
    await tester.pumpAndSettle();

    expect(find.text('前往下载'), findsNothing);
    expect(
      container.read(appSettingsProvider).updateDismissedDate,
      localDateKey(DateTime.now()),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('dialog shows placeholder when notes empty', (tester) async {
    await _pumpDialog(tester, release: _sampleRelease(bodyHtml: ''));
    expect(find.text('该版本暂未填写更新说明。'), findsOneWidget);
  });

  testWidgets(
    'Android update keeps apkUpdateController alive while downloading',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final tempDir = Directory.systemTemp.createTempSync('uomoe_dialog_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final adapter = _HangingDownloadAdapter();
      final downloadDio = Dio()..httpClientAdapter = adapter;
      final release = _sampleRelease(
        assets: [
          ReleaseAsset(
            name: 'uomoe-1.2.0-android-arm64-v8a.apk',
            downloadUrl: Uri.parse(
              'https://example.com/uomoe-1.2.0-android-arm64-v8a.apk',
            ),
            size: 1024,
            sha256: 'deadbeef',
          ),
        ],
      );

      final container = await _pumpDialog(
        tester,
        release: release,
        extraOverrides: [
          apkInstallerProvider.overrideWithValue(_FakeApkInstaller()),
          updateDownloadDioProvider.overrideWithValue(downloadDio),
          updateUpdatesDirProvider.overrideWithValue(
            () async => Directory('${tempDir.path}/updates'),
          ),
        ],
      );

      await tester.tap(find.text('更新'));
      for (var i = 0; i < 20 && !adapter.started.isCompleted; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        container.read(apkUpdateControllerProvider).value,
        isA<ApkUpdateDownloading>(),
      );
      expect(adapter.started.isCompleted, isTrue);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('取消'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(find.text('更新'), findsOneWidget);
    },
  );

  testWidgets(
    'installerLaunched state offers reinstall and close to dismiss dialog',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final tempDir = Directory.systemTemp.createTempSync('uomoe_launched_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final apkBytes = utf8.encode('fake-apk-bytes');
      final apkSha = sha256.convert(apkBytes).toString();
      final adapter = FakeHttpAdapter()
        ..enqueue(FakeResponse.bytes(200, apkBytes));
      final downloadDio = Dio()..httpClientAdapter = adapter;
      final fakeInstaller = _FakeApkInstaller();
      final release = _sampleRelease(
        assets: [
          ReleaseAsset(
            name: 'uomoe-1.2.0-android-arm64-v8a.apk',
            downloadUrl: Uri.parse(
              'https://example.com/uomoe-1.2.0-android-arm64-v8a.apk',
            ),
            size: apkBytes.length,
            sha256: apkSha,
          ),
        ],
      );

      final container = await _pumpDialog(
        tester,
        release: release,
        extraOverrides: [
          apkInstallerProvider.overrideWithValue(fakeInstaller),
          updateDownloadDioProvider.overrideWithValue(downloadDio),
          updateUpdatesDirProvider.overrideWithValue(
            () async => Directory('${tempDir.path}/updates'),
          ),
        ],
      );

      await tester.tap(find.text('更新'));
      for (var i = 0; i < 20 && fakeInstaller.installCount == 0; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pumpAndSettle();

      expect(fakeInstaller.installCount, 1);
      expect(
        container.read(apkUpdateControllerProvider).value,
        isA<ApkUpdateInstallerLaunched>(),
      );
      expect(
        find.text('已打开系统安装界面。如果取消了安装，可以重新打开。'),
        findsOneWidget,
      );
      expect(find.text('重新安装'), findsOneWidget);
      expect(find.text('关闭'), findsOneWidget);

      await tester.tap(find.text('重新安装'));
      await tester.pumpAndSettle();
      expect(fakeInstaller.installCount, 2);

      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        container.read(appSettingsProvider).updateDismissedDate,
        localDateKey(DateTime.now()),
      );
    },
  );
}
