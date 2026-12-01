import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/tabs/grades_logic.dart';

void main() {
  group('sortAssignmentsByDueDate', () {
    test('sorts dated assignments ascending and places undated last', () {
      final d1 = DateTime.utc(2026, 12, 1, 12, 0);
      final d2 = DateTime.utc(2026, 12, 5, 12, 0);
      final d3 = DateTime.utc(2026, 12, 10, 12, 0);

      final items = [
        const Assignment(id: 1, name: 'Undated A'),
        Assignment(id: 2, name: 'Due 10th', dueAt: d3),
        Assignment(id: 3, name: 'Due 1st', dueAt: d1),
        const Assignment(id: 4, name: 'Undated B'),
        Assignment(id: 5, name: 'Due 5th', dueAt: d2),
      ];

      final sorted = sortAssignmentsByDueDate(items);

      expect(sorted.map((a) => a.id).toList(), [3, 5, 2, 1, 4]);
    });

    test('preserves input order on equal due dates', () {
      final due = DateTime.utc(2026, 12, 2, 17, 0);
      final items = [
        Assignment(id: 10, name: 'First', dueAt: due),
        Assignment(id: 20, name: 'Second', dueAt: due),
        Assignment(id: 30, name: 'Third', dueAt: due),
      ];

      final sorted = sortAssignmentsByDueDate(items);

      expect(sorted.map((a) => a.id).toList(), [10, 20, 30]);
    });

    test('handles empty input', () {
      expect(sortAssignmentsByDueDate(const []), isEmpty);
    });
  });

  group('formatGradeNumber', () {
    test('formats integers, one decimal, two decimals, and negative zero', () {
      expect(formatGradeNumber(90.0), '90');
      expect(formatGradeNumber(84.5), '84.5');
      expect(formatGradeNumber(84.25), '84.25');
      expect(formatGradeNumber(84.567), '84.57');
      expect(formatGradeNumber(-0.0), '0');
    });
  });

  group('formatCourseTotalGrade', () {
    test('formats score with distinct letter grade', () {
      expect(
        formatCourseTotalGrade(currentScore: 84.5, currentGrade: 'A'),
        '84.5% (A)',
      );
    });

    test('avoids duplicating numeric grade matching score', () {
      expect(
        formatCourseTotalGrade(currentScore: 90.0, currentGrade: '90%'),
        '90%',
      );
      expect(
        formatCourseTotalGrade(currentScore: 84.5, currentGrade: '84.5'),
        '84.5%',
      );
    });

    test('formats score-only, grade-only, and missing values', () {
      expect(
        formatCourseTotalGrade(currentScore: 72.0, currentGrade: null),
        '72%',
      );
      expect(
        formatCourseTotalGrade(currentScore: null, currentGrade: 'Pass'),
        'Pass',
      );
      expect(
        formatCourseTotalGrade(currentScore: null, currentGrade: '   '),
        isNull,
      );
    });
  });

  group('formatAssignmentGradeScore', () {
    test('formats score/points, non-numeric grade, ungraded, and no points', () {
      const gradedWithPoints = Assignment(
        id: 1,
        name: 'Lab 1',
        pointsPossible: 20,
        submission: Submission(id: 1, score: 18, grade: '18'),
      );
      const gradedWithLetter = Assignment(
        id: 2,
        name: 'Essay',
        pointsPossible: 100,
        submission: Submission(id: 2, score: 75.5, grade: 'First'),
      );
      const gradeOnly = Assignment(
        id: 3,
        name: 'Attendance',
        submission: Submission(id: 3, grade: 'complete'),
      );
      const ungradedWithPoints = Assignment(
        id: 4,
        name: 'Coursework',
        pointsPossible: 50,
      );
      const ungradedNoPoints = Assignment(id: 5, name: 'Survey');

      expect(formatAssignmentGradeScore(gradedWithPoints), '18 / 20');
      expect(formatAssignmentGradeScore(gradedWithLetter), '75.5 / 100 (First)');
      expect(formatAssignmentGradeScore(gradeOnly), 'complete');
      expect(formatAssignmentGradeScore(ungradedWithPoints), '– / 50');
      expect(formatAssignmentGradeScore(ungradedNoPoints), '–');
    });
  });

  group('gradeRowStatusFor', () {
    test('maps excused, missing, late, notGraded, and graded via statusOf', () {
      const excused = Assignment(
        id: 1,
        name: 'A',
        submission: Submission(id: 1, excused: true, missing: true),
      );
      const missing = Assignment(
        id: 2,
        name: 'B',
        submission: Submission(id: 2, missing: true),
      );
      const lateUnsubmittedGrade = Assignment(
        id: 3,
        name: 'C',
        submission: Submission(id: 3, late: true),
      );
      const submittedPending = Assignment(
        id: 4,
        name: 'D',
        submission: Submission(id: 4, workflowState: 'submitted'),
      );
      const unsubmitted = Assignment(id: 5, name: 'E');
      const gradedOnTime = Assignment(
        id: 6,
        name: 'F',
        submission: Submission(id: 6, workflowState: 'graded', score: 10),
      );
      const gradedLate = Assignment(
        id: 7,
        name: 'G',
        submission: Submission(
          id: 7,
          workflowState: 'graded',
          score: 8,
          late: true,
        ),
      );

      expect(gradeRowStatusFor(excused), GradeRowStatus.excused);
      expect(gradeRowStatusFor(missing), GradeRowStatus.missing);
      expect(gradeRowStatusFor(lateUnsubmittedGrade), GradeRowStatus.late);
      expect(gradeRowStatusFor(submittedPending), GradeRowStatus.notGraded);
      expect(gradeRowStatusFor(unsubmitted), GradeRowStatus.notGraded);
      expect(gradeRowStatusFor(gradedOnTime), isNull);
      expect(gradeRowStatusFor(gradedLate), GradeRowStatus.late);
    });
  });
}
