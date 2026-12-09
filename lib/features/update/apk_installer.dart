import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform abstraction for Android ABI lookup, install permission, and APK
/// installation.
abstract interface class ApkInstaller {
  Future<List<String>> supportedAbis();
  Future<bool> canInstall();
  Future<void> openInstallSettings();
  Future<void> install(String path);
}

/// [ApkInstaller] backed by the `uk.felixchen.uomoe/updater` MethodChannel.
class MethodChannelApkInstaller implements ApkInstaller {
  static const MethodChannel _channel = MethodChannel(
    'uk.felixchen.uomoe/updater',
  );

  @override
  Future<List<String>> supportedAbis() async {
    final abis = await _channel.invokeListMethod<String>('supportedAbis');
    return abis ?? const [];
  }

  @override
  Future<bool> canInstall() async {
    final allowed = await _channel.invokeMethod<bool>('canInstall');
    return allowed ?? false;
  }

  @override
  Future<void> openInstallSettings() async {
    await _channel.invokeMethod<void>('openInstallSettings');
  }

  @override
  Future<void> install(String path) async {
    await _channel.invokeMethod<void>('install', {'path': path});
  }
}

final apkInstallerProvider = Provider<ApkInstaller>(
  (ref) => MethodChannelApkInstaller(),
);
