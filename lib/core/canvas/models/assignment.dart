import 'json_helpers.dart';
import 'submission.dart';

class Assignment {
  const Assignment({
    required this.id,
    required this.name,
    this.courseId,
    this.descriptionHtml,
    this.dueAt,
    this.unlockAt,
    this.lockAt,
    this.pointsPossible,
    this.submissionTypes = const [],
    this.allowedExtensions = const [],
    this.externalToolUrl,
    this.isNewQuiz = false,
    this.quizId,
    this.htmlUrl,
    this.submission,
  });

  final int id;
  final String name;
  final int? courseId;
  final String? descriptionHtml;
  final DateTime? dueAt;
  final DateTime? unlockAt;
  final DateTime? lockAt;
  final double? pointsPossible;
  final List<String> submissionTypes;
  final List<String> allowedExtensions;
  final Uri? externalToolUrl;
  final bool isNewQuiz;
  final int? quizId;
  final Uri? htmlUrl;
  final Submission? submission;

  bool get isExternalTool =>
      submissionTypes.contains('external_tool') || externalToolUrl != null;

  factory Assignment.fromJson(Map<String, Object?> json) {
    final extTag = json['external_tool_tag_attributes'];
    final extUrl = extTag is Map ? parseUri(extTag['url']) : null;
    final rawSub = json['submission'];

    return Assignment(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      courseId: parseInt(json['course_id']),
      descriptionHtml: json['description'] as String?,
      dueAt: parseDate(json['due_at']),
      unlockAt: parseDate(json['unlock_at']),
      lockAt: parseDate(json['lock_at']),
      pointsPossible: parseDouble(json['points_possible']),
      submissionTypes: parseStringList(json['submission_types']),
      allowedExtensions: parseStringList(json['allowed_extensions']),
      externalToolUrl: extUrl,
      isNewQuiz: (json['is_quiz_lti_assignment'] as bool?) ?? false,
      quizId: parseInt(json['quiz_id']),
      htmlUrl: parseUri(json['html_url']),
      submission: rawSub is Map
          ? Submission.fromJson(rawSub.cast<String, Object?>())
          : null,
    );
  }
}
