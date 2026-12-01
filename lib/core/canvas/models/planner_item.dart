import 'json_helpers.dart';

class PlannerOverride {
  const PlannerOverride({
    required this.id,
    this.markedComplete = false,
  });

  final int id;
  final bool markedComplete;

  factory PlannerOverride.fromJson(Map<String, Object?> json) {
    return PlannerOverride(
      id: (json['id'] as num).toInt(),
      markedComplete: (json['marked_complete'] as bool?) ?? false,
    );
  }
}

class PlannerItem {
  const PlannerItem({
    required this.plannableType,
    required this.plannableId,
    required this.title,
    this.courseId,
    this.contextName,
    this.plannableDate,
    this.pointsPossible,
    this.htmlUrl,
    this.submitted = false,
    this.graded = false,
    this.needsGrading = false,
    this.dismissed = false,
    this.override,
  });

  final String plannableType;
  final int plannableId;
  final String title;
  final int? courseId;
  final String? contextName;
  final DateTime? plannableDate;
  final double? pointsPossible;
  final Uri? htmlUrl;
  final bool submitted;
  final bool graded;
  final bool needsGrading;
  final bool dismissed;
  final PlannerOverride? override;

  factory PlannerItem.fromJson(Map<String, Object?> json) {
    final plannable = json['plannable'];
    final pMap = plannable is Map ? plannable : const {};
    final submissions = json['submissions'];
    final sMap = submissions is Map ? submissions : const {};
    final rawOverride = json['planner_override'];
    final oMap =
        rawOverride is Map ? rawOverride.cast<String, Object?>() : null;
    final parsedOverride =
        oMap != null && oMap['id'] is num
            ? PlannerOverride.fromJson(oMap)
            : null;

    return PlannerItem(
      plannableType: (json['plannable_type'] as String?) ?? '',
      plannableId: parseInt(json['plannable_id']) ?? parseInt(pMap['id']) ?? 0,
      title: (pMap['title'] as String?) ?? (pMap['name'] as String?) ?? '',
      courseId: parseInt(json['course_id']),
      contextName: json['context_name'] as String?,
      plannableDate: parseDate(json['plannable_date'] ?? pMap['due_at']),
      pointsPossible: parseDouble(pMap['points_possible']),
      htmlUrl: parseUri(json['html_url']),
      submitted: (sMap['submitted'] as bool?) ?? false,
      graded: (sMap['graded'] as bool?) ?? false,
      needsGrading: (sMap['needs_grading'] as bool?) ?? false,
      dismissed: (oMap?['dismissed'] as bool?) ?? false,
      override: parsedOverride,
    );
  }
}
