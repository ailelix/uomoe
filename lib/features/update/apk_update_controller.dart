import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/update/apk_selection.dart';
import '../../core/update/github_release_client.dart';
import '../../core/update/release_info.dart';
import 'apk_installer.dart';

/// Failure modes for in-app Android APK download and installation.
enum ApkUpdateFailure {
  noAsset,
  network,
  checksumUnavailable,
  checksumMismatch,
  installFailed,
}

/// UI state of [ApkUpdateController].
sealed class ApkUpdateState {
  const ApkUpdateState();
}

final class ApkUpdateIdle extends ApkUpdateState {
  const ApkUpdateIdle();
}

final class ApkUpdateDownloading extends ApkUpdateState {
  const ApkUpdateDownloading(this.received, this.total);

  final int received;
  final int total;
}

final class ApkUpdateVerifying extends ApkUpdateState {
  const ApkUpdateVerifying();
}

final class ApkUpdateNeedsPermission extends ApkUpdateState {
  const ApkUpdateNeedsPermission();
}

final class ApkUpdateInstalling extends ApkUpdateState {
  const ApkUpdateInstalling();
}

final class ApkUpdateInstallerLaunched extends ApkUpdateState {
  const ApkUpdateInstallerLaunched();
}

final class ApkUpdateFailed extends ApkUpdateState {
  const ApkUpdateFailed(this.reason);

  final ApkUpdateFailure reason;
}

/// Coordinates APK asset selection, download, SHA-256 verification,
/// permission checks, and launching the Android package installer.
class ApkUpdateController extends ValueNotifier<ApkUpdateState> {
  ApkUpdateController({
    required this._dio,
    required this._client,
    required this._installer,
    required this._updatesDir,
  }) : super(const ApkUpdateIdle());

  final Dio _dio;
  final GithubReleaseClient _client;
  final ApkInstaller _installer;
  final Future<Directory> Function() _updatesDir;

  int _runId = 0;
  CancelToken? _cancelToken;
  File? _activeFile;
  String? _verifiedApkPath;

  /// Starts downloading, verifying, and installing the APK for [release].
  Future<void> start(ReleaseInfo release) async {
    _cancelActiveTransfer();
    final runId = ++_runId;
    _verifiedApkPath = null;

    final version =
        release.version?.toString() ??
        (release.tagName.startsWith('v')
            ? release.tagName.substring(1)
            : release.tagName);

    final List<String> abis;
    try {
      abis = await _installer.supportedAbis();
    } catch (_) {
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.noAsset);
      return;
    }
    if (_isStale(runId)) return;

    final asset = selectApkAsset(
      release.assets,
      version: version,
      supportedAbis: abis,
    );
    if (asset == null) {
      value = const ApkUpdateFailed(ApkUpdateFailure.noAsset);
      return;
    }

    final Directory dir;
    try {
      dir = await _updatesDir();
      await _clearDirectory(dir);
    } catch (_) {
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.network);
      return;
    }
    if (_isStale(runId)) return;

    final sep = dir.path.endsWith(Platform.pathSeparator)
        ? ''
        : Platform.pathSeparator;
    final targetFile = File('${dir.path}$sep${asset.name}');
    _activeFile = targetFile;
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;

    value = ApkUpdateDownloading(0, asset.size);

    try {
      await _dio.downloadUri(
        asset.downloadUrl,
        targetFile.path,
        cancelToken: cancelToken,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (_isStale(runId)) return;
          final effectiveTotal = total > 0 ? total : asset.size;
          value = ApkUpdateDownloading(received, effectiveTotal);
        },
      );
    } catch (error) {
      _deleteFileBestEffort(targetFile);
      if (_isStale(runId) ||
          (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
      value = const ApkUpdateFailed(ApkUpdateFailure.network);
      return;
    } finally {
      if (identical(_cancelToken, cancelToken)) {
        _cancelToken = null;
      }
    }
    if (_isStale(runId)) {
      _deleteFileBestEffort(targetFile);
      return;
    }

    value = const ApkUpdateVerifying();

    final expectedSha = await _resolveExpectedSha256(release, asset, runId);
    if (_isStale(runId)) {
      _deleteFileBestEffort(targetFile);
      return;
    }
    if (expectedSha == null) {
      _deleteFileBestEffort(targetFile);
      return;
    }

    try {
      final digest = await sha256.bind(targetFile.openRead()).first;
      if (_isStale(runId)) {
        _deleteFileBestEffort(targetFile);
        return;
      }
      if (digest.toString().toLowerCase() != expectedSha) {
        _deleteFileBestEffort(targetFile);
        value = const ApkUpdateFailed(ApkUpdateFailure.checksumMismatch);
        return;
      }
    } catch (_) {
      _deleteFileBestEffort(targetFile);
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.checksumMismatch);
      return;
    }

    _verifiedApkPath = targetFile.path;

    final bool allowed;
    try {
      allowed = await _installer.canInstall();
    } catch (_) {
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.installFailed);
      return;
    }
    if (_isStale(runId)) return;

    if (!allowed) {
      value = const ApkUpdateNeedsPermission();
      return;
    }

    await _performInstall(targetFile.path, runId);
  }

  /// Cancels any in-flight download, removes partial files, and resets to idle.
  void cancel() {
    _runId++;
    _cancelActiveTransfer();
    _verifiedApkPath = null;
    value = const ApkUpdateIdle();
  }

  /// Opens Android's unknown-app-sources permission screen when awaiting
  /// install permission.
  Future<void> openInstallSettings() async {
    if (value is! ApkUpdateNeedsPermission) return;
    try {
      await _installer.openInstallSettings();
    } catch (_) {
      if (value is ApkUpdateNeedsPermission) {
        value = const ApkUpdateFailed(ApkUpdateFailure.installFailed);
      }
    }
  }

  /// Re-checks install permission on app resume and starts installation once
  /// granted.
  Future<void> onResumed() async {
    if (value is! ApkUpdateNeedsPermission) return;
    final path = _verifiedApkPath;
    if (path == null) return;
    final runId = _runId;

    final bool allowed;
    try {
      allowed = await _installer.canInstall();
    } catch (_) {
      return;
    }
    if (_isStale(runId) || value is! ApkUpdateNeedsPermission) return;
    if (!allowed) return;

    await _performInstall(path, runId);
  }

  /// Relaunches the system package installer for the already-verified APK.
  Future<void> reinstall() async {
    final path = _verifiedApkPath;
    if (path == null || !File(path).existsSync()) {
      value = const ApkUpdateFailed(ApkUpdateFailure.installFailed);
      return;
    }
    final runId = _runId;
    final bool allowed;
    try {
      allowed = await _installer.canInstall();
    } catch (_) {
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.installFailed);
      return;
    }
    if (_isStale(runId)) return;
    if (!allowed) {
      value = const ApkUpdateNeedsPermission();
      return;
    }
    await _performInstall(path, runId);
  }

  Future<String?> _resolveExpectedSha256(
    ReleaseInfo release,
    ReleaseAsset asset,
    int runId,
  ) async {
    final direct = asset.sha256;
    if (direct != null && direct.isNotEmpty) {
      return direct.toLowerCase();
    }

    ReleaseAsset? sumsAsset;
    for (final candidate in release.assets) {
      if (candidate.name == 'SHA256SUMS.txt') {
        sumsAsset = candidate;
        break;
      }
    }
    if (sumsAsset == null) {
      value = const ApkUpdateFailed(ApkUpdateFailure.checksumUnavailable);
      return null;
    }

    final String sumsText;
    try {
      sumsText = await _client.fetchText(sumsAsset.downloadUrl);
    } catch (_) {
      if (!_isStale(runId)) {
        value = const ApkUpdateFailed(ApkUpdateFailure.network);
      }
      return null;
    }
    if (_isStale(runId)) return null;

    final parsed = sha256FromSumsFile(sumsText, asset.name);
    if (parsed == null) {
      value = const ApkUpdateFailed(ApkUpdateFailure.checksumUnavailable);
      return null;
    }
    return parsed;
  }

  Future<void> _performInstall(String path, int runId) async {
    value = const ApkUpdateInstalling();
    try {
      await _installer.install(path);
      if (_isStale(runId)) return;
      value = const ApkUpdateInstallerLaunched();
    } catch (_) {
      if (_isStale(runId)) return;
      value = const ApkUpdateFailed(ApkUpdateFailure.installFailed);
    }
  }

  bool _isStale(int runId) => runId != _runId;

  void _cancelActiveTransfer() {
    _cancelToken?.cancel();
    _cancelToken = null;
    final activeFile = _activeFile;
    _activeFile = null;
    if (activeFile != null) {
      _deleteFileBestEffort(activeFile);
    }
  }

  static Future<void> _clearDirectory(Directory dir) async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
      return;
    }
    await for (final entity in dir.list()) {
      await entity.delete(recursive: true);
    }
  }

  static void _deleteFileBestEffort(File file) {
    try {
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Best-effort cleanup of partial or failed update files.
    }
  }
}
