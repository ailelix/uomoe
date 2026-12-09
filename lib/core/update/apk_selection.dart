import 'dart:convert';

import 'release_info.dart';

/// Picks the best APK asset for [version] and [supportedAbis], falling back
/// to the universal APK when no ABI-specific build is available.
ReleaseAsset? selectApkAsset(
  List<ReleaseAsset> assets, {
  required String version,
  required List<String> supportedAbis,
}) {
  for (final abi in supportedAbis) {
    final target = 'uomoe-$version-android-$abi.apk';
    for (final asset in assets) {
      if (asset.name == target) return asset;
    }
  }
  final universal = 'uomoe-$version-android-universal.apk';
  for (final asset in assets) {
    if (asset.name == universal) return asset;
  }
  return null;
}

/// Extracts the lowercase SHA-256 hex digest for [fileName] from a
/// `sha256sum`-formatted file (`<hex>  <name>` or `<hex> *<name>`).
String? sha256FromSumsFile(String contents, String fileName) {
  for (final line in LineSplitter.split(contents)) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length < 2) continue;
    final hex = parts[0];
    final rawName = parts[1];
    final name = rawName.startsWith('*') ? rawName.substring(1) : rawName;
    if (hex.isNotEmpty && name == fileName) {
      return hex.toLowerCase();
    }
  }
  return null;
}
