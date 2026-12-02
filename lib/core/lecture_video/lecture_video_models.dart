/// Metadata parsed from a lecture recording's `/embedded/<videoId>` page.
class LectureVideoInfo {
  const LectureVideoInfo({
    required this.videoId,
    required this.title,
    this.addedAt,
    this.captionsUrl,
  });

  final String videoId;
  final String title;
  final DateTime? addedAt;
  final Uri? captionsUrl;
}

/// Resolved playback details for a lecture recording, including the temporary
/// signed stream URL.
class LectureVideo extends LectureVideoInfo {
  const LectureVideo({
    required super.videoId,
    required super.title,
    super.addedAt,
    super.captionsUrl,
    required this.streamUrl,
    this.expiresAt,
  });

  final Uri streamUrl;
  final DateTime? expiresAt;
}
