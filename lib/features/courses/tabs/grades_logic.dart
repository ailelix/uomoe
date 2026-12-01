import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_status.dart';

/// Status badge shown alongside an assignment row on the Grades screen
/// (spec §6.5.4).
enum GradeRowStatus {
  late,
  missing,
  excused,
  notGraded,
}

/// Maps [assignment] and its embedded [Submission] to the status badge shown
/// on the Grades screen using [statusOf] (spec §6.5.4).
///
/// - `excused` → [GradeRowStatus.excused]
/// - `missing` → [GradeRowStatus.missing]
/// - `late` → [GradeRowStatus.late]
/// - `submitted` or `notSubmitted` → [GradeRowStatus.notGraded]
/// - `graded` → [GradeRowStatus.late] if the graded submission was late,
///   otherwise `null` (the score itself indicates it is graded).
GradeRowStatus? gradeRowStatusFor(Assignment assignment) {
  final submission = assignment.submission;
  final status = statusOf(assignment, submission);
  return switch (status) {
    AssignmentStatus.excused => GradeRowStatus.excused,
    AssignmentStatus.missing => GradeRowStatus.missing,
    AssignmentStatus.late => GradeRowStatus.late,
    AssignmentStatus.submitted ||
    AssignmentStatus.notSubmitted => GradeRowStatus.notGraded,
    AssignmentStatus.graded =>
      (submission?.late ?? false) ? GradeRowStatus.late : null,
  };
}

/// Sorts [assignments] ascending by `dueAt`, placing undated assignments
/// (`dueAt == null`) last and preserving relative order on ties (spec §6.5.4).
List<Assignment> sortAssignmentsByDueDate(List<Assignment> assignments) {
  if (assignments.length <= 1) {
    return List<Assignment>.of(assignments);
  }
  final indexed = <(int index, Assignment item)>[
    for (var i = 0; i < assignments.length; i++) (i, assignments[i]),
  ];
  indexed.sort((a, b) {
    final dueA = a.$2.dueAt;
    final dueB = b.$2.dueAt;
    if (dueA != null && dueB != null) {
      final cmp = dueA.compareTo(dueB);
      if (cmp != 0) return cmp;
      return a.$1.compareTo(b.$1);
    }
    if (dueA != null) return -1;
    if (dueB != null) return 1;
    return a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

/// Formats a numeric score or percentage with up to 2 decimal places, dropping
/// unnecessary trailing zeros (e.g. `90.0` → `'90'`, `84.50` → `'84.5'`,
/// `84.25` → `'84.25'`).
String formatGradeNumber(double value) {
  final rounded = (value * 100).round() / 100;
  final normalized = rounded == 0 ? 0.0 : rounded;
  if (normalized == normalized.roundToDouble()) {
    return normalized.round().toString();
  }
  final fixed = normalized.toStringAsFixed(2);
  if (fixed.endsWith('0')) {
    return fixed.substring(0, fixed.length - 1);
  }
  return fixed;
}

/// Formats the course header total score and letter grade (spec §6.5.4).
///
/// Returns `null` when neither [currentScore] nor a non-empty [currentGrade]
/// is available. Avoids duplicating the grade when it repeats the numeric
/// percentage.
String? formatCourseTotalGrade({
  required double? currentScore,
  required String? currentGrade,
}) {
  final trimmedGrade = currentGrade?.trim();
  final hasGrade = trimmedGrade != null && trimmedGrade.isNotEmpty;

  if (currentScore != null) {
    final numberText = formatGradeNumber(currentScore);
    final scoreText = '$numberText%';
    if (hasGrade && !_gradeDuplicatesScore(trimmedGrade, currentScore)) {
      return '$scoreText ($trimmedGrade)';
    }
    return scoreText;
  }

  if (hasGrade) {
    return trimmedGrade;
  }

  return null;
}

/// Formats a single assignment's score/points display on the Grades list
/// (spec §6.5.4).
///
/// Examples: `'18 / 20'`, `'18 / 20 (A)'`, `'18'`, `'Pass'`, `'– / 20'`, `'–'`.
String formatAssignmentGradeScore(Assignment assignment) {
  final score = assignment.submission?.score;
  final trimmedGrade = assignment.submission?.grade?.trim();
  final hasGrade = trimmedGrade != null && trimmedGrade.isNotEmpty;
  final pointsPossible = assignment.pointsPossible;

  if (score != null) {
    final scoreText = formatGradeNumber(score);
    final base = pointsPossible != null
        ? '$scoreText / ${formatGradeNumber(pointsPossible)}'
        : scoreText;
    if (hasGrade && !_gradeDuplicatesScore(trimmedGrade, score)) {
      return '$base ($trimmedGrade)';
    }
    return base;
  }

  if (hasGrade) {
    return trimmedGrade;
  }

  if (pointsPossible != null) {
    return '– / ${formatGradeNumber(pointsPossible)}';
  }

  return '–';
}

bool _gradeDuplicatesScore(String grade, double score) {
  final stripped = grade.endsWith('%')
      ? grade.substring(0, grade.length - 1).trim()
      : grade;
  final parsed = double.tryParse(stripped);
  if (parsed != null && (parsed - score).abs() < 0.005) {
    return true;
  }
  final formatted = formatGradeNumber(score);
  return stripped == formatted;
}
