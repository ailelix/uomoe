import 'json_helpers.dart';

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    this.messageHtml,
    this.postedAt,
    this.authorName,
    this.authorAvatarUrl,
    this.htmlUrl,
    this.contextCode,
    this.readState,
  });

  final int id;
  final String title;
  final String? messageHtml;
  final DateTime? postedAt;
  final String? authorName;
  final Uri? authorAvatarUrl;
  final Uri? htmlUrl;
  final String? contextCode;
  final String? readState;

  factory Announcement.fromJson(Map<String, Object?> json) {
    final author = json['author'];
    final authorMap = author is Map ? author : null;
    return Announcement(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      messageHtml: json['message'] as String?,
      postedAt: parseDate(json['posted_at']),
      authorName: authorMap?['display_name'] as String?,
      authorAvatarUrl: parseUri(authorMap?['avatar_image_url']),
      htmlUrl: parseUri(json['html_url']),
      contextCode: json['context_code'] as String?,
      readState: json['read_state'] as String?,
    );
  }
}
