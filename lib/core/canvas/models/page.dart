import 'json_helpers.dart';

class CanvasPageSummary {
  const CanvasPageSummary({
    required this.url,
    required this.title,
    this.frontPage = false,
    this.updatedAt,
  });

  final String url;
  final String title;
  final bool frontPage;
  final DateTime? updatedAt;

  factory CanvasPageSummary.fromJson(Map<String, Object?> json) {
    return CanvasPageSummary(
      url: (json['url'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      frontPage: (json['front_page'] as bool?) ?? false,
      updatedAt: parseDate(json['updated_at']),
    );
  }
}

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
