import 'package:uomoe/core/uomoe_core.dart';

/// Playback source for [VideoPlayerPage]: a lecture recording, a Canvas
/// Studio embed, or a native Canvas media file.
sealed class VideoSource {
  const VideoSource();

  String get downloadKey;
  String get progressKey;

  /// Branch-relative app route, e.g. `video/<id>` or
  /// `studio/<courseId>/<mediaId>`; combine with a shell branch root via
  /// `videoLocation`.
  String get subRoute;

  Duration get startAt;
}

/// A `video.manchester.ac.uk` lecture recording.
final class LectureSource extends VideoSource {
  const LectureSource(this.videoId);

  final String videoId;

  @override
  String get downloadKey => lectureDownloadKey(videoId);

  @override
  String get progressKey => videoId;

  @override
  String get subRoute => 'video/$videoId';

  @override
  Duration get startAt => Duration.zero;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LectureSource && other.videoId == videoId);

  @override
  int get hashCode => videoId.hashCode;

  @override
  String toString() => 'LectureSource($videoId)';
}

/// A Canvas Studio embed resolved inside [courseId].
final class StudioSource extends VideoSource {
  const StudioSource({
    required this.courseId,
    required this.mediaId,
    this.startAt = Duration.zero,
  });

  final int courseId;
  final String mediaId;

  @override
  final Duration startAt;

  @override
  String get downloadKey => studioDownloadKey(courseId, mediaId);

  @override
  String get progressKey => downloadKey;

  @override
  String get subRoute {
    final base = 'studio/$courseId/$mediaId';
    return startAt > Duration.zero ? '$base?t=${startAt.inSeconds}' : base;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudioSource &&
          other.courseId == courseId &&
          other.mediaId == mediaId &&
          other.startAt == startAt);

  @override
  int get hashCode => Object.hash(courseId, mediaId, startAt);

  @override
  String toString() =>
      'StudioSource(courseId: $courseId, mediaId: $mediaId, startAt: $startAt)';
}

/// A video file uploaded straight into Canvas rich content and embedded via
/// `media_attachments_iframe/<fileId>`.
final class CanvasMediaSource extends VideoSource {
  const CanvasMediaSource(this.fileId);

  final int fileId;

  @override
  String get downloadKey => canvasMediaDownloadKey(fileId);

  @override
  String get progressKey => downloadKey;

  @override
  String get subRoute => 'media/$fileId';

  @override
  Duration get startAt => Duration.zero;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CanvasMediaSource && other.fileId == fileId);

  @override
  int get hashCode => fileId.hashCode;

  @override
  String toString() => 'CanvasMediaSource($fileId)';
}

/// Reconstructs a [VideoSource] from a [VideoDownloadStore] key, or returns
/// `null` for unrecognised or malformed keys.
VideoSource? sourceForDownloadKey(String key) {
  const lecturePrefix = 'lecture-';
  if (key.startsWith(lecturePrefix)) {
    final videoId = key.substring(lecturePrefix.length);
    if (videoId.isEmpty) return null;
    return LectureSource(videoId);
  }

  const studioPrefix = 'studio-';
  if (key.startsWith(studioPrefix)) {
    final rest = key.substring(studioPrefix.length);
    final sep = rest.indexOf('-');
    if (sep <= 0) return null;
    final courseId = int.tryParse(rest.substring(0, sep));
    final mediaId = rest.substring(sep + 1);
    if (courseId == null || mediaId.isEmpty) return null;
    return StudioSource(courseId: courseId, mediaId: mediaId);
  }

  const canvasMediaPrefix = 'canvasmedia-';
  if (key.startsWith(canvasMediaPrefix)) {
    final fileId = int.tryParse(key.substring(canvasMediaPrefix.length));
    if (fileId == null || fileId <= 0) return null;
    return CanvasMediaSource(fileId);
  }

  return null;
}

/// Builds the Canvas file page used as the web fallback for a
/// [CanvasMediaSource].
Uri canvasFileWebUrl(int fileId) =>
    Uri.https('canvas.manchester.ac.uk', '/files/$fileId');

/// Builds the Canvas `external_tools/retrieve` web fallback URL for a locked
/// Studio embed.
Uri studioWebUrl(int courseId, String mediaId) {
  final launch = Uri.https('uom.instructuremedia.com', '/lti/launch', {
    'custom_arc_launch_type': 'bare_embed',
    'custom_arc_media_id': mediaId,
  });
  return Uri.https(
    'canvas.manchester.ac.uk',
    '/courses/$courseId/external_tools/retrieve',
    {
      'display': 'borderless',
      'url': launch.toString(),
    },
  );
}
