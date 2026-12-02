final _srtTimestampPattern = RegExp(r'(\d{2}:\d{2}:\d{2}),(\d{3})');

/// Converts SubRip (`.srt`) subtitle text into WebVTT text.
String srtToVtt(String srt) {
  var normalized = srt.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (normalized.startsWith('\uFEFF')) {
    normalized = normalized.substring(1);
  }
  final converted = normalized.replaceAllMapped(
    _srtTimestampPattern,
    (m) => '${m[1]}.${m[2]}',
  );
  return 'WEBVTT\n\n$converted';
}
