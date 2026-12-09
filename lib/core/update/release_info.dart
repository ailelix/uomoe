import 'app_semver.dart';

/// A downloadable asset attached to a GitHub Release.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
    this.sha256,
  });

  factory ReleaseAsset.fromJson(Map<String, Object?> json) {
    final digest = json['digest'];
    String? sha256;
    if (digest is String && digest.startsWith('sha256:')) {
      final hex = digest.substring('sha256:'.length).trim();
      if (hex.isNotEmpty) {
        sha256 = hex.toLowerCase();
      }
    }
    return ReleaseAsset(
      name: json['name'] as String,
      downloadUrl: Uri.parse(json['browser_download_url'] as String),
      size: (json['size'] as num).toInt(),
      sha256: sha256,
    );
  }

  final String name;
  final Uri downloadUrl;
  final int size;
  final String? sha256;
}

/// Metadata and rendered HTML notes for a GitHub Release.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.version,
    required this.htmlUrl,
    required this.bodyHtml,
    required this.assets,
  });

  factory ReleaseInfo.fromJson(Map<String, Object?> json) {
    final tagName = json['tag_name'] as String;
    final rawAssets = json['assets'] as List<Object?>? ?? const [];
    final assets = List<ReleaseAsset>.unmodifiable(
      rawAssets
          .whereType<Map>()
          .map(
            (entry) => ReleaseAsset.fromJson(
              entry.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(growable: false),
    );
    return ReleaseInfo(
      tagName: tagName,
      version: AppSemver.tryParse(tagName),
      htmlUrl: Uri.parse(json['html_url'] as String),
      bodyHtml: (json['body_html'] as String?) ?? '',
      assets: assets,
    );
  }

  final String tagName;
  final AppSemver? version;
  final Uri htmlUrl;
  final String bodyHtml;
  final List<ReleaseAsset> assets;
}
