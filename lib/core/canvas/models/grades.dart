class CourseGrade {
  const CourseGrade({
    required this.courseId,
    required this.courseName,
    this.courseCode,
    this.currentScore,
    this.currentGrade,
    this.finalScore,
    this.finalGrade,
  });

  final int courseId;
  final String courseName;
  final String? courseCode;
  final double? currentScore;
  final String? currentGrade;
  final double? finalScore;
  final String? finalGrade;
}

class AssignmentGrade {
  const AssignmentGrade({
    required this.assignmentId,
    required this.assignmentName,
    this.pointsPossible,
    this.score,
    this.grade,
    this.gradedAt,
    this.dueAt,
    this.late = false,
    this.missing = false,
  });

  final int assignmentId;
  final String assignmentName;
  final double? pointsPossible;
  final double? score;
  final String? grade;
  final DateTime? gradedAt;
  final DateTime? dueAt;
  final bool late;
  final bool missing;
}

class CourseUnread {
  const CourseUnread({
    required this.courseId,
    required this.discussionsUnread,
    required this.announcementsUnread,
  });

  final int courseId;
  final int discussionsUnread;
  final int announcementsUnread;

  int get total => discussionsUnread + announcementsUnread;
}
