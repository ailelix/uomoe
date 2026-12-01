import 'json_helpers.dart';

class Course {
  const Course({
    required this.id,
    required this.name,
    this.courseCode,
    this.workflowState,
    this.termName,
    this.imageUrl,
    this.syllabusBody,
    this.currentScore,
    this.currentGrade,
    this.finalScore,
    this.finalGrade,
  });

  final int id;
  final String name;
  final String? courseCode;
  final String? workflowState;
  final String? termName;
  final Uri? imageUrl;
  final String? syllabusBody;
  final double? currentScore;
  final String? currentGrade;
  final double? finalScore;
  final String? finalGrade;

  factory Course.fromJson(Map<String, Object?> json) {
    final term = json['term'];
    final termName = term is Map ? term['name'] as String? : null;

    double? currentScore;
    String? currentGrade;
    double? finalScore;
    String? finalGrade;
    final enrollments = json['enrollments'];
    if (enrollments is List) {
      for (final raw in enrollments) {
        if (raw is! Map) continue;
        currentScore ??= parseDouble(raw['computed_current_score']);
        currentGrade ??= raw['computed_current_grade'] as String?;
        finalScore ??= parseDouble(raw['computed_final_score']);
        finalGrade ??= raw['computed_final_grade'] as String?;
      }
    }

    return Course(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      courseCode: json['course_code'] as String?,
      workflowState: json['workflow_state'] as String?,
      termName: termName,
      imageUrl: parseUri(json['image_download_url'] ?? json['course_image']),
      syllabusBody: json['syllabus_body'] as String?,
      currentScore: currentScore,
      currentGrade: currentGrade,
      finalScore: finalScore,
      finalGrade: finalGrade,
    );
  }
}
