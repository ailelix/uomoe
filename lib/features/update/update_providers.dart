import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/app_info.dart';
import '../../core/update/app_semver.dart';
import '../../core/update/github_release_client.dart';
import '../../core/update/release_info.dart';
import 'apk_installer.dart';
import 'apk_update_controller.dart';

/// Semantic version of the currently running app build.
final AppSemver currentAppSemver = AppSemver.tryParse(appVersion)!;

/// Provides the GitHub Releases client configured for [appRepositoryUrl].
final githubReleaseClientProvider = Provider<GithubReleaseClient>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'User-Agent': 'uomoe/$appVersion'},
    ),
  );
  ref.onDispose(dio.close);
  return GithubReleaseClient(dio: dio, repositoryUrl: appRepositoryUrl);
});

/// Fetches and caches release notes for the currently installed version.
final currentReleaseNotesProvider = FutureProvider<ReleaseInfo?>((ref) {
  return ref
      .watch(githubReleaseClientProvider)
      .fetchByTag('v$currentAppSemver');
});

/// Provides the [Dio] instance used for downloading APK update payloads.
final updateDownloadDioProvider = Provider.autoDispose<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      headers: const {'User-Agent': 'uomoe/$appVersion'},
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

/// Resolves the directory where APK updates are staged.
final updateUpdatesDirProvider = Provider<Future<Directory> Function()>((ref) {
  return () async {
    final cacheDir = await getApplicationCacheDirectory();
    final sep = cacheDir.path.endsWith(Platform.pathSeparator)
        ? ''
        : Platform.pathSeparator;
    return Directory('${cacheDir.path}${sep}updates');
  };
});

/// Provides the Android in-app APK update controller for an open update dialog.
final apkUpdateControllerProvider = Provider.autoDispose<ApkUpdateController>((
  ref,
) {
  final controller = ApkUpdateController(
    dio: ref.watch(updateDownloadDioProvider),
    client: ref.watch(githubReleaseClientProvider),
    installer: ref.watch(apkInstallerProvider),
    updatesDir: ref.watch(updateUpdatesDirProvider),
  );
  ref.onDispose(() {
    controller.cancel();
    controller.dispose();
  });
  return controller;
});
