import 'package:html/parser.dart' as html_parser;

import 'lecture_video_models.dart';

final _captionsPattern = RegExp(r'const captions = "([^"]*)"');

const _months = <String, int>{
  'Jan': 1,
  'Feb': 2,
  'Mar': 3,
  'Apr': 4,
  'May': 5,
  'Jun': 6,
  'Jul': 7,
  'Aug': 8,
  'Sep': 9,
  'Oct': 10,
  'Nov': 11,
  'Dec': 12,
};

/// Parses metadata from the HTML of `/embedded/<videoId>`.
LectureVideoInfo parseEmbedPage(String html, String videoId) {
  final doc = html_parser.parse(html);
  final title =
      doc.querySelector('.video-information .title')?.text.trim() ?? '';
  final addedText = doc.querySelector('.video-information .added')?.text;
  final addedAt = addedText == null ? null : _parseAddedDate(addedText);

  Uri? captionsUrl;
  final match = _captionsPattern.firstMatch(html);
  final rawCaptions = match?.group(1)?.trim();
  if (rawCaptions != null && rawCaptions.isNotEmpty) {
    final parsed = Uri.tryParse(rawCaptions);
    if (parsed != null && parsed.hasScheme) {
      captionsUrl = parsed;
    }
  }

  return LectureVideoInfo(
    videoId: videoId,
    title: title,
    addedAt: addedAt,
    captionsUrl: captionsUrl,
  );
}

DateTime? _parseAddedDate(String raw) {
  var value = raw.trim();
  if (value.startsWith('Added on')) {
    value = value.substring('Added on'.length).trim();
  }
  final parts = value.split(RegExp(r'\s+'));
  // Expected: EEE MMM dd HH:mm:ss zzz yyyy (timezone token ignored).
  if (parts.length != 6) return null;

  final month = _months[parts[1]];
  final day = int.tryParse(parts[2]);
  final timeParts = parts[3].split(':');
  final year = int.tryParse(parts[5]);
  if (month == null || day == null || timeParts.length != 3 || year == null) {
    return null;
  }

  final hour = int.tryParse(timeParts[0]);
  final minute = int.tryParse(timeParts[1]);
  final second = int.tryParse(timeParts[2]);
  if (hour == null || minute == null || second == null) return null;

  final parsed = DateTime(year, month, day, hour, minute, second);
  if (parsed.year != year ||
      parsed.month != month ||
      parsed.day != day ||
      parsed.hour != hour ||
      parsed.minute != minute ||
      parsed.second != second) {
    return null;
  }
  return parsed;
}
