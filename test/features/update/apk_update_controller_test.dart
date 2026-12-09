import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/github_release_client.dart';
import 'package:uomoe/core/update/release_info.dart';
import 'package:uomoe/features/update/apk_installer.dart';
import 'package:uomoe/features/update/apk_update_controller.dart';

import '../../support/fake_http_adapter.dart';

class _FakeApkInstaller implements ApkInstaller {
  List<String> abis = const ['arm64-v8a', 'armeabi-v7a'];
  bool allowInstall = true;
  int openInstallSettingsCount = 0;
  final List<String> installedPaths = [];

  @override
  Future<List<String>> supportedAbis() async => abis;

  @override
  Future<bool> canInstall() async => allowInstall;

  @override
  Future<void> openInstallSettings() async {
    openInstallSettingsCount++;
  }

  @override
  Future<void> install(String path) async {
    installedPaths.add(path);
  }
}

class _CancellingAdapter implements HttpClientAdapter {
  final Completer<void> requestStarted = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!requestStarted.isCompleted) {
      requestStarted.complete();
    }
    final controller = StreamController<Uint8List>();
    controller.add(Uint8List.fromList([1, 2, 3, 4]));
    cancelFuture?.whenComplete(() {
      if (!controller.isClosed) {
        controller.close();
      }
    });
    return ResponseBody(controller.stream, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory tempDir;
  late FakeHttpAdapter adapter;
  late Dio dio;
  late GithubReleaseClient client;
  late _FakeApkInstaller installer;
  late ApkUpdateController controller;

  final apkBytes = utf8.encode('fake-apk-binary-payload');
  final apkSha = sha256.convert(apkBytes).toString();

  ReleaseInfo makeRelease({
    String version = '1.2.0',
    List<ReleaseAsset>? assets,
  }) {
    return ReleaseInfo(
      tagName: 'v$version',
      version: AppSemver.tryParse(version),
      htmlUrl: Uri.parse(
        'https://github.com/ailelix/uomoe/releases/tag/v$version',
      ),
      bodyHtml: '<p>Release $version</p>',
      assets:
          assets ??
          [
            ReleaseAsset(
              name: 'uomoe-$version-android-arm64-v8a.apk',
              downloadUrl: Uri.parse(
                'https://example.com/uomoe-$version-android-arm64-v8a.apk',
              ),
              size: apkBytes.length,
              sha256: apkSha,
            ),
          ],
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('uomoe_update_test_');
    adapter = FakeHttpAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    client = GithubReleaseClient(
      dio: dio,
      repositoryUrl: Uri.parse('https://github.com/ailelix/uomoe'),
    );
    installer = _FakeApkInstaller();
    controller = ApkUpdateController(
      dio: dio,
      client: client,
      installer: installer,
      updatesDir: () async => Directory('${tempDir.path}/updates'),
    );
  });

  tearDown(() async {
    controller.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('happy path installs verified apk', () async {
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));
    final states = <ApkUpdateState>[];
    controller.addListener(() => states.add(controller.value));

    await controller.start(makeRelease());

    expect(states.any((s) => s is ApkUpdateDownloading), isTrue);
    expect(states.any((s) => s is ApkUpdateVerifying), isTrue);
    expect(states.any((s) => s is ApkUpdateInstalling), isTrue);
    expect(states.last, isA<ApkUpdateInstallerLaunched>());
    expect(installer.installedPaths, hasLength(1));
    expect(
      installer.installedPaths.single,
      endsWith('uomoe-1.2.0-android-arm64-v8a.apk'),
    );
    expect(File(installer.installedPaths.single).existsSync(), isTrue);
  });

  test('falls back to SHA256SUMS when digest missing', () async {
    final release = makeRelease(
      assets: [
        ReleaseAsset(
          name: 'uomoe-1.2.0-android-arm64-v8a.apk',
          downloadUrl: Uri.parse(
            'https://example.com/uomoe-1.2.0-android-arm64-v8a.apk',
          ),
          size: apkBytes.length,
        ),
        ReleaseAsset(
          name: 'SHA256SUMS.txt',
          downloadUrl: Uri.parse('https://example.com/SHA256SUMS.txt'),
          size: 128,
        ),
      ],
    );
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));
    adapter.enqueue(
      FakeResponse(200, body: '$apkSha  uomoe-1.2.0-android-arm64-v8a.apk\n'),
    );

    await controller.start(release);

    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
    expect(installer.installedPaths, hasLength(1));
  });

  test('checksum mismatch fails and deletes file', () async {
    final release = makeRelease(
      assets: [
        ReleaseAsset(
          name: 'uomoe-1.2.0-android-arm64-v8a.apk',
          downloadUrl: Uri.parse(
            'https://example.com/uomoe-1.2.0-android-arm64-v8a.apk',
          ),
          size: apkBytes.length,
          sha256: '0000000000000000',
        ),
      ],
    );
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(release);

    expect(
      controller.value,
      isA<ApkUpdateFailed>().having(
        (f) => f.reason,
        'reason',
        ApkUpdateFailure.checksumMismatch,
      ),
    );
    final updates = Directory('${tempDir.path}/updates');
    expect(updates.listSync(), isEmpty);
    expect(installer.installedPaths, isEmpty);
  });

  test('no checksum available fails', () async {
    final release = makeRelease(
      assets: [
        ReleaseAsset(
          name: 'uomoe-1.2.0-android-arm64-v8a.apk',
          downloadUrl: Uri.parse(
            'https://example.com/uomoe-1.2.0-android-arm64-v8a.apk',
          ),
          size: apkBytes.length,
        ),
      ],
    );
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(release);

    expect(
      controller.value,
      isA<ApkUpdateFailed>().having(
        (f) => f.reason,
        'reason',
        ApkUpdateFailure.checksumUnavailable,
      ),
    );
    expect(Directory('${tempDir.path}/updates').listSync(), isEmpty);
  });

  test('no matching asset fails', () async {
    installer.abis = const ['x86'];
    await controller.start(makeRelease());

    expect(
      controller.value,
      isA<ApkUpdateFailed>().having(
        (f) => f.reason,
        'reason',
        ApkUpdateFailure.noAsset,
      ),
    );
  });

  test('stays in needsPermission when resumed without permission', () async {
    installer.allowInstall = false;
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(makeRelease());
    expect(controller.value, isA<ApkUpdateNeedsPermission>());

    await controller.openInstallSettings();
    expect(installer.openInstallSettingsCount, 1);

    await controller.onResumed();
    expect(controller.value, isA<ApkUpdateNeedsPermission>());
    expect(installer.openInstallSettingsCount, 1);
    expect(installer.installedPaths, isEmpty);
  });

  test('resumed with permission installs', () async {
    installer.allowInstall = false;
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(makeRelease());
    expect(controller.value, isA<ApkUpdateNeedsPermission>());

    installer.allowInstall = true;
    await controller.onResumed();

    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
    expect(installer.installedPaths, hasLength(1));
  });

  test('cancel deletes partial file and returns to idle', () async {
    final cancellingAdapter = _CancellingAdapter();
    final cancelDio = Dio()..httpClientAdapter = cancellingAdapter;
    final cancelController = ApkUpdateController(
      dio: cancelDio,
      client: client,
      installer: installer,
      updatesDir: () async => Directory('${tempDir.path}/updates'),
    );
    addTearDown(cancelController.dispose);

    final future = cancelController.start(makeRelease());
    await cancellingAdapter.requestStarted.future;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    cancelController.cancel();
    await future;

    expect(cancelController.value, isA<ApkUpdateIdle>());
    final updates = Directory('${tempDir.path}/updates');
    expect(updates.existsSync(), isTrue);
    expect(updates.listSync(), isEmpty);
  });

  test('retry after network failure redownloads', () async {
    adapter.enqueueError(DioExceptionType.connectionError);
    await controller.start(makeRelease());

    expect(
      controller.value,
      isA<ApkUpdateFailed>().having(
        (f) => f.reason,
        'reason',
        ApkUpdateFailure.network,
      ),
    );

    adapter.enqueue(FakeResponse.bytes(200, apkBytes));
    await controller.start(makeRelease());

    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
    final files = Directory('${tempDir.path}/updates').listSync();
    expect(files, hasLength(1));
    expect(installer.installedPaths, hasLength(1));
  });

  test('install success moves to installerLaunched', () async {
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(makeRelease());

    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
  });

  test('reinstall relaunches installer without redownloading', () async {
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(makeRelease());
    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
    expect(adapter.requests, hasLength(1));
    expect(installer.installedPaths, hasLength(1));

    await controller.reinstall();

    expect(controller.value, isA<ApkUpdateInstallerLaunched>());
    expect(adapter.requests, hasLength(1));
    expect(installer.installedPaths, hasLength(2));
    expect(installer.installedPaths[1], installer.installedPaths[0]);
  });

  test('reinstall fails when verified apk file is missing', () async {
    adapter.enqueue(FakeResponse.bytes(200, apkBytes));

    await controller.start(makeRelease());
    expect(controller.value, isA<ApkUpdateInstallerLaunched>());

    File(installer.installedPaths.single).deleteSync();
    await controller.reinstall();

    expect(
      controller.value,
      isA<ApkUpdateFailed>().having(
        (f) => f.reason,
        'reason',
        ApkUpdateFailure.installFailed,
      ),
    );
  });
}
