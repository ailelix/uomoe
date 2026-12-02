import '../auth/canvas/canvas_constants.dart';

/// Parsed Canvas Studio embed target extracted from a Canvas retrieve URL or a
/// Studio LTI launch URL.
class StudioEmbed {
  const StudioEmbed({
    this.courseId,
    required this.mediaId,
    this.startAt = Duration.zero,
  });

  final int? courseId;
  final String mediaId;
  final Duration startAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudioEmbed &&
          other.courseId == courseId &&
          other.mediaId == mediaId &&
          other.startAt == startAt);

  @override
  int get hashCode => Object.hash(courseId, mediaId, startAt);

  @override
  String toString() =>
      'StudioEmbed(courseId: $courseId, mediaId: $mediaId, startAt: $startAt)';
}

/// Recognises a Canvas Studio embed from either:
/// - `https://canvas.manchester.ac.uk/courses/<cid>/external_tools/retrieve?url=<encoded Studio URL>`
/// - `https://*.instructuremedia.com/lti/launch?...&custom_arc_media_id=<id>`
StudioEmbed? studioEmbedOf(Uri url) {
  final scheme = url.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;

  final host = url.host.toLowerCase();
  final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();

  if (host == canvasDomain &&
      segments.length == 4 &&
      segments[0] == 'courses' &&
      segments[2] == 'external_tools' &&
      segments[3] == 'retrieve') {
    final courseId = int.tryParse(segments[1]);
    if (courseId == null) return null;
    final rawInner = url.queryParameters['url'];
    if (rawInner == null || rawInner.isEmpty) return null;
    final innerUri = Uri.tryParse(rawInner);
    if (innerUri == null) return null;
    final innerEmbed = _studioLaunchEmbedOf(innerUri);
    if (innerEmbed == null) return null;
    return StudioEmbed(
      courseId: courseId,
      mediaId: innerEmbed.mediaId,
      startAt: innerEmbed.startAt,
    );
  }

  return _studioLaunchEmbedOf(url);
}

StudioEmbed? _studioLaunchEmbedOf(Uri url) {
  final scheme = url.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;

  final host = url.host.toLowerCase();
  final isStudioHost =
      host == 'instructuremedia.com' || host.endsWith('.instructuremedia.com');
  if (!isStudioHost) return null;

  final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 2 || segments[0] != 'lti' || segments[1] != 'launch') {
    return null;
  }

  final mediaId = url.queryParameters['custom_arc_media_id'];
  if (mediaId == null || mediaId.isEmpty) return null;

  final rawStart = url.queryParameters['custom_arc_start_at'];
  final startSeconds = rawStart == null
      ? null
      : (int.tryParse(rawStart) ?? double.tryParse(rawStart)?.floor());
  final startAt = startSeconds != null && startSeconds > 0
      ? Duration(seconds: startSeconds)
      : Duration.zero;

  return StudioEmbed(mediaId: mediaId, startAt: startAt);
}
