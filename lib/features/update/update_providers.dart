import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_info.dart';
import '../../core/update/app_semver.dart';
import '../../core/update/github_release_client.dart';
import '../../core/update/release_info.dart';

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
