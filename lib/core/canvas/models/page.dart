import 'json_helpers.dart';

class CanvasPage {
  const CanvasPage({
    required this.url,
    required this.title,
    this.body,
    this.updatedAt,
    this.frontPage = false,
    this.published = true,
  });

  final String url;
  final String title;
  final String? body;
  final DateTime? updatedAt;
  final bool frontPage;
  final bool published;

  factory CanvasPage.fromJson(Map<String, Object?> json) {
    return CanvasPage(
      url: (json['url'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      body: json['body'] as String?,
      updatedAt: parseDate(json['updated_at']),
      frontPage: (json['front_page'] as bool?) ?? false,
      published: (json['published'] as bool?) ?? true,
    );
  }
}
