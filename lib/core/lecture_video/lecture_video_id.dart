/// Hostname serving Manchester lecture recordings.
const lectureVideoHost = 'video.manchester.ac.uk';

final _videoIdPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Recognises a Manchester lecture video ID from an embed or file URL, or
/// returns `null` for unrecognised URLs (including portal `/lectures/` pages).
String? lectureVideoIdOf(Uri url) {
  if (url.scheme != 'http' && url.scheme != 'https') return null;
  if (url.host.toLowerCase() != lectureVideoHost) return null;

  final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 2) return null;

  final prefix = segments[0];
  if (prefix != 'embedded' && prefix != 'weblounge-files') return null;

  final id = segments[1];
  return _videoIdPattern.hasMatch(id) ? id : null;
}
