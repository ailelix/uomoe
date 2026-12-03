import '../auth/canvas/canvas_constants.dart';

/// Returns the Canvas file id of a native Canvas media embed, i.e. a video or
/// audio file uploaded straight into the rich content editor:
/// `https://canvas.manchester.ac.uk/media_attachments_iframe/<fileId>?type=video&verifier=…`
///
/// The embed is a regular Canvas file, so it plays through
/// `GET /api/v1/files/<fileId>` rather than the Studio LTI flow.
int? canvasMediaFileIdOf(Uri url) {
  final scheme = url.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (url.host.toLowerCase() != canvasDomain) return null;

  final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 2 || segments[0] != 'media_attachments_iframe') {
    return null;
  }
  final id = int.tryParse(segments[1]);
  return id != null && id > 0 ? id : null;
}
