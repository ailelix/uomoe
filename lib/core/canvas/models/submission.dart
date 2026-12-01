import 'file.dart';
import 'json_helpers.dart';

class SubmissionComment {
  const SubmissionComment({
    required this.id,
    this.authorName,
    this.authorId,
    this.comment = '',
    this.createdAt,
    this.attachments = const [],
  });

  final int id;
  final String? authorName;
  final int? authorId;
  final String comment;
  final DateTime? createdAt;
  final List<CanvasFile> attachments;

  factory SubmissionComment.fromJson(Map<String, Object?> json) {
    return SubmissionComment(
      id: (json['id'] as num).toInt(),
      authorName: json['author_name'] as String?,
      authorId: parseInt(json['author_id']),
      comment: (json['comment'] as String?) ?? '',
      createdAt: parseDate(json['created_at']),
      attachments: parseObjectList(json['attachments'], CanvasFile.fromJson),
    );
  }
}

class RubricCriterionAssessment {
  const RubricCriterionAssessment({
    this.points,
    this.ratingId,
    this.comments,
  });

  final double? points;
  final String? ratingId;
  final String? comments;

  factory RubricCriterionAssessment.fromJson(Map<String, Object?> json) {
    return RubricCriterionAssessment(
      points: parseDouble(json['points']),
      ratingId: json['rating_id'] as String?,
      comments: json['comments'] as String?,
    );
  }
}

class Submission {
  const Submission({
    required this.id,
    this.assignmentId,
    this.userId,
    this.workflowState,
    this.submittedAt,
    this.gradedAt,
    this.score,
    this.grade,
    this.late = false,
    this.missing = false,
    this.excused = false,
    this.attempt,
    this.submissionType,
    this.body,
    this.url,
    this.attachments = const [],
    this.comments = const [],
    this.rubricAssessment = const {},
    this.history = const [],
  });

  final int id;
  final int? assignmentId;
  final int? userId;
  final String? workflowState;
  final DateTime? submittedAt;
  final DateTime? gradedAt;
  final double? score;
  final String? grade;
  final bool late;
  final bool missing;
  final bool excused;
  final int? attempt;
  final String? submissionType;
  final String? body;
  final Uri? url;
  final List<CanvasFile> attachments;
  final List<SubmissionComment> comments;
  final Map<String, RubricCriterionAssessment> rubricAssessment;
  final List<Submission> history;

  factory Submission.fromJson(Map<String, Object?> json) {
    final rawRubric = json['rubric_assessment'];
    final rubric = <String, RubricCriterionAssessment>{};
    if (rawRubric is Map) {
      for (final entry in rawRubric.entries) {
        if (entry.key is String && entry.value is Map) {
          rubric[entry.key as String] = RubricCriterionAssessment.fromJson(
            (entry.value as Map).cast<String, Object?>(),
          );
        }
      }
    }

    return Submission(
      id: (json['id'] as num).toInt(),
      assignmentId: parseInt(json['assignment_id']),
      userId: parseInt(json['user_id']),
      workflowState: json['workflow_state'] as String?,
      submittedAt: parseDate(json['submitted_at']),
      gradedAt: parseDate(json['graded_at']),
      score: parseDouble(json['score']),
      grade: json['grade'] as String?,
      late: (json['late'] as bool?) ?? false,
      missing: (json['missing'] as bool?) ?? false,
      excused: (json['excused'] as bool?) ?? false,
      attempt: parseInt(json['attempt']),
      submissionType: json['submission_type'] as String?,
      body: json['body'] as String?,
      url: parseUri(json['url']),
      attachments: parseObjectList(json['attachments'], CanvasFile.fromJson),
      comments: parseObjectList(
        json['submission_comments'],
        SubmissionComment.fromJson,
      ),
      rubricAssessment: rubric,
      history: parseObjectList(json['submission_history'], Submission.fromJson),
    );
  }
}
