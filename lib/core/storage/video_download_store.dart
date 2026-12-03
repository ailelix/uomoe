import 'dart:convert';
import 'dart:io';

final _validVideoKeyPattern = RegExp(r'^[A-Za-z0-9-]+$');

/// Builds the storage key for a downloaded lecture recording.
String lectureDownloadKey(String videoId) => 'lecture-$videoId';

/// Builds the storage key for a downloaded Canvas Studio video.
String studioDownloadKey(int courseId, String mediaId) =>
    'studio-$courseId-$mediaId';

/// Builds the storage key for a downloaded native Canvas media file (a video
/// uploaded straight into a page and embedded via `media_attachments_iframe`).
String canvasMediaDownloadKey(int fileId) => 'canvasmedia-$fileId';

/// Metadata and local file handles for an offline downloaded video.
class DownloadedVideo {
  const DownloadedVideo({
    required this.key,
    required this.title,
    required this.video,
    this.captions,
    required this.size,
    required this.downloadedAt,
  });

  final String key;
  final String title;
  final File video;
  final File? captions;
  final int size;
  final DateTime downloadedAt;
}

/// Manages offline video downloads inside `<support>/core/video_downloads`.
class VideoDownloadStore {
  VideoDownloadStore(this._dir);

  final Directory _dir;

  Directory _itemDir(String key) {
    if (!_validVideoKeyPattern.hasMatch(key)) {
      throw ArgumentError.value(key, 'key', 'Invalid video download key');
    }
    return Directory('${_dir.path}${Platform.pathSeparator}$key');
  }

  /// Returns the downloaded video for [key], or `null` if not present.
  Future<DownloadedVideo?> find(String key) async {
    final dir = _itemDir(key);
    if (!await dir.exists()) return null;

    final sep = Platform.pathSeparator;
    final videoFile = File('${dir.path}${sep}video.mp4');
    final metaFile = File('${dir.path}${sep}meta.json');
    if (!await videoFile.exists() || !await metaFile.exists()) {
      return null;
    }

    final Map<String, Object?> meta;
    try {
      final decoded = jsonDecode(await metaFile.readAsString());
      if (decoded is! Map) return null;
      meta = decoded.cast<String, Object?>();
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }

    final title = meta['title'];
    final rawDate = meta['downloadedAt'];
    final downloadedAt =
        rawDate is String ? DateTime.tryParse(rawDate)?.toUtc() : null;
    if (title is! String || downloadedAt == null) {
      return null;
    }

    final captionsFile = File('${dir.path}${sep}captions.vtt');
    final hasCaptions = await captionsFile.exists();
    final stat = await videoFile.stat();

    return DownloadedVideo(
      key: key,
      title: title,
      video: videoFile,
      captions: hasCaptions ? captionsFile : null,
      size: stat.size,
      downloadedAt: downloadedAt,
    );
  }

  /// Atomically writes a downloaded video via `video.mp4.part` and stores
  /// `meta.json` and optional `captions.vtt`. Cleans up incomplete artifacts on
  /// failure.
  Future<DownloadedVideo> save(
    String key,
    String title,
    Future<void> Function(File target) writeVideo, {
    String? captionsVtt,
  }) async {
    final dir = _itemDir(key);
    await dir.create(recursive: true);

    final sep = Platform.pathSeparator;
    final videoFile = File('${dir.path}${sep}video.mp4');
    final partFile = File('${dir.path}${sep}video.mp4.part');
    final captionsFile = File('${dir.path}${sep}captions.vtt');
    final metaFile = File('${dir.path}${sep}meta.json');

    if (await partFile.exists()) {
      await partFile.delete();
    }

    try {
      await writeVideo(partFile);
      if (!await partFile.exists()) {
        throw StateError('Download writer did not create target file');
      }

      final downloadedAt = DateTime.now().toUtc();
      await metaFile.writeAsString(
        jsonEncode({
          'title': title,
          'downloadedAt': downloadedAt.toIso8601String(),
        }),
      );

      if (captionsVtt != null) {
        await captionsFile.writeAsString(captionsVtt);
      } else if (await captionsFile.exists()) {
        await captionsFile.delete();
      }

      if (await videoFile.exists()) {
        await videoFile.delete();
      }
      final committed = await partFile.rename(videoFile.path);
      final stat = await committed.stat();

      return DownloadedVideo(
        key: key,
        title: title,
        video: committed,
        captions: captionsVtt != null ? captionsFile : null,
        size: stat.size,
        downloadedAt: downloadedAt,
      );
    } catch (_) {
      if (await partFile.exists()) {
        await partFile.delete();
      }
      if (!await videoFile.exists() && await dir.exists()) {
        await dir.delete(recursive: true);
      }
      rethrow;
    }
  }

  /// Lists all downloaded videos sorted newest first by `downloadedAt`.
  Future<List<DownloadedVideo>> list() async {
    if (!await _dir.exists()) return const [];
    final results = <DownloadedVideo>[];
    await for (final entity in _dir.list()) {
      if (entity is! Directory) continue;
      final folderName = entity.uri.pathSegments.lastWhere(
        (s) => s.isNotEmpty,
        orElse: () => '',
      );
      if (!_validVideoKeyPattern.hasMatch(folderName)) continue;
      final found = await find(folderName);
      if (found != null) results.add(found);
    }
    results.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    return results;
  }

  /// Deletes the downloaded video for [key], if present.
  Future<void> delete(String key) async {
    final dir = _itemDir(key);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Removes all downloaded videos.
  Future<void> clear() async {
    if (await _dir.exists()) {
      await _dir.delete(recursive: true);
    }
  }
}
