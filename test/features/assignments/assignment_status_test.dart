import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_status.dart';

Assignment _assignment({
  int id = 1,
  String name = 'Assignment',
  DateTime? dueAt,
  List<String> submissionTypes = const [],
  Uri? externalToolUrl,
  bool isNewQuiz = false,
  int? quizId,
}) {
  return Assignment(
    id: id,
    name: name,
    dueAt: dueAt,
    submissionTypes: submissionTypes,
    externalToolUrl: externalToolUrl,
    isNewQuiz: isNewQuiz,
    quizId: quizId,
  );
}

Submission _submission({
  int id = 10,
  String? workflowState,
  DateTime? submittedAt,
  DateTime? gradedAt,
  double? score,
  String? grade,
  bool late = false,
  bool missing = false,
  bool excused = false,
  int? attempt,
  List<SubmissionComment> comments = const [],
  List<Submission> history = const [],
}) {
  return Submission(
    id: id,
    workflowState: workflowState,
    submittedAt: submittedAt,
    gradedAt: gradedAt,
    score: score,
    grade: grade,
    late: late,
    missing: missing,
    excused: excused,
    attempt: attempt,
    comments: comments,
    history: history,
  );
}

void main() {
  final assignment = _assignment();
  final submittedAt = DateTime.utc(2026, 12, 1, 10, 0);
  final gradedAt = DateTime.utc(2026, 12, 2, 10, 0);

  group('statusOf precedence', () {
    test('returns notSubmitted when submission is null or unsubmitted placeholder', () {
      expect(statusOf(assignment, null), AssignmentStatus.notSubmitted);
      expect(
        statusOf(assignment, _submission(workflowState: 'unsubmitted')),
        AssignmentStatus.notSubmitted,
      );
    });

    test('excused beats graded, missing, late, and submitted', () {
      expect(
        statusOf(
          assignment,
          _submission(
            excused: true,
            workflowState: 'graded',
            score: 80,
            grade: 'A',
            gradedAt: gradedAt,
            missing: true,
            late: true,
            submittedAt: submittedAt,
          ),
        ),
        AssignmentStatus.excused,
      );
    });

    test('graded beats missing, late, and submitted', () {
      expect(
        statusOf(
          assignment,
          _submission(
            workflowState: 'graded',
            score: 75,
            late: true,
            submittedAt: submittedAt,
          ),
        ),
        AssignmentStatus.graded,
      );
      expect(
        statusOf(
          assignment,
          _submission(
            score: 0,
            missing: true,
          ),
        ),
        AssignmentStatus.graded,
      );
      expect(
        statusOf(
          assignment,
          _submission(
            grade: 'Pass',
            late: true,
          ),
        ),
        AssignmentStatus.graded,
      );
      expect(
        statusOf(
          assignment,
          _submission(
            gradedAt: gradedAt,
            submittedAt: submittedAt,
          ),
        ),
        AssignmentStatus.graded,
      );
    });

    test('missing beats late and submitted', () {
      expect(
        statusOf(
          assignment,
          _submission(
            missing: true,
            late: true,
            submittedAt: submittedAt,
            workflowState: 'submitted',
          ),
        ),
        AssignmentStatus.missing,
      );
    });

    test('late beats submitted', () {
      expect(
        statusOf(
          assignment,
          _submission(
            late: true,
            submittedAt: submittedAt,
            workflowState: 'submitted',
          ),
        ),
        AssignmentStatus.late,
      );
    });

    test('returns submitted when submitted without late/missing/graded/excused', () {
      expect(
        statusOf(
          assignment,
          _submission(submittedAt: submittedAt, workflowState: 'submitted'),
        ),
        AssignmentStatus.submitted,
      );
      expect(
        statusOf(
          assignment,
          _submission(workflowState: 'pending_review'),
        ),
        AssignmentStatus.submitted,
      );
      expect(
        statusOf(
          assignment,
          _submission(attempt: 1),
        ),
        AssignmentStatus.submitted,
      );
    });
  });

  group('submitActionsFor', () {
    test('maps external_tool and New Quiz to [openTool]', () {
      expect(
        submitActionsFor(_assignment(submissionTypes: const ['external_tool'])),
        [SubmitAction.openTool],
      );
      expect(
        submitActionsFor(_assignment(isNewQuiz: true)),
        [SubmitAction.openTool],
      );
      expect(
        submitActionsFor(
          _assignment(
            submissionTypes: const ['external_tool'],
            isNewQuiz: true,
          ),
        ),
        [SubmitAction.openTool],
      );
      expect(
        submitActionsFor(
          _assignment(
            externalToolUrl: Uri.parse('https://tools.example.edu/launch'),
          ),
        ),
        [SubmitAction.openTool],
      );
    });

    test('maps on_paper, none, not_graded, and empty types to [none]', () {
      expect(
        submitActionsFor(_assignment(submissionTypes: const ['on_paper'])),
        [SubmitAction.none],
      );
      expect(
        submitActionsFor(_assignment(submissionTypes: const ['none'])),
        [SubmitAction.none],
      );
      expect(
        submitActionsFor(_assignment(submissionTypes: const ['not_graded'])),
        [SubmitAction.none],
      );
      expect(
        submitActionsFor(_assignment()),
        [SubmitAction.none],
      );
    });

    test('maps mixed upload + text + url preserving Canvas order and removing duplicates', () {
      expect(
        submitActionsFor(
          _assignment(
            submissionTypes: const ['online_upload', 'online_text_entry'],
          ),
        ),
        [SubmitAction.upload, SubmitAction.text],
      );
      expect(
        submitActionsFor(
          _assignment(
            submissionTypes: const [
              'online_url',
              'online_text_entry',
              'online_url',
              'online_upload',
              'online_text_entry',
            ],
          ),
        ),
        [SubmitAction.url, SubmitAction.text, SubmitAction.upload],
      );
    });
  });

  group('groupAssignments', () {
    test('groups into upcoming (due >= now), past (due < now), and noDueDate and omits empty groups', () {
      final now = DateTime.utc(2026, 12, 1, 12, 0);
      final dueNow = _assignment(id: 1, name: 'Due Now', dueAt: now);
      final upcomingLater = _assignment(
        id: 2,
        name: 'Due Tomorrow',
        dueAt: DateTime.utc(2026, 12, 2, 12, 0),
      );
      final pastRecent = _assignment(
        id: 3,
        name: 'Past Recent',
        dueAt: DateTime.utc(2026, 11, 30, 23, 59),
      );
      final pastOlder = _assignment(
        id: 4,
        name: 'Past Older',
        dueAt: DateTime.utc(2026, 11, 1, 12, 0),
      );
      final undated = _assignment(id: 5, name: 'Undated');

      final grouped = groupAssignments(
        [upcomingLater, pastOlder, undated, dueNow, pastRecent],
        now,
      );

      expect(grouped.map((g) => g.$1).toList(), [
        AssignmentGroup.upcoming,
        AssignmentGroup.past,
        AssignmentGroup.noDueDate,
      ]);
      expect(grouped[0].$2.map((a) => a.id).toList(), [1, 2]);
      expect(grouped[1].$2.map((a) => a.id).toList(), [3, 4]);
      expect(grouped[2].$2.map((a) => a.id).toList(), [5]);

      final onlyUpcoming = groupAssignments([dueNow], now);
      expect(onlyUpcoming.map((g) => g.$1).toList(), [AssignmentGroup.upcoming]);
    });
  });

  group('parseSubmissionUrl and file helpers', () {
    test('accepts http/https URLs with host and rejects invalid schemes or blanks', () {
      expect(
        parseSubmissionUrl('  https://example.com/project  '),
        Uri.parse('https://example.com/project'),
      );
      expect(
        parseSubmissionUrl('http://localhost:8080/demo'),
        Uri.parse('http://localhost:8080/demo'),
      );
      expect(parseSubmissionUrl(''), isNull);
      expect(parseSubmissionUrl('example.com'), isNull);
      expect(parseSubmissionUrl('javascript:alert(1)'), isNull);
      expect(parseSubmissionUrl('ftp://example.com/file'), isNull);
      expect(parseSubmissionUrl('https://'), isNull);
      expect(parseSubmissionUrl('https://example.com/has space'), isNull);
    });

    test('formats file sizes and resolves MIME types safely', () {
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(2048), '2.0 KB');
      expect(formatFileSize(1536 * 1024), '1.5 MB');
      expect(mimeTypeForFileName('report.PDF'), 'application/pdf');
      expect(mimeTypeForFileName('photo.jpg'), 'image/jpeg');
      expect(mimeTypeForFileName('archive.unknown'), 'application/octet-stream');
    });

    test('selects latest submission comment and sorts attempts newest first', () {
      final c1 = SubmissionComment(
        id: 1,
        comment: 'Earlier',
        createdAt: DateTime.utc(2026, 12, 1, 9, 0),
      );
      final c2 = SubmissionComment(
        id: 2,
        comment: 'Latest',
        createdAt: DateTime.utc(2026, 12, 2, 9, 0),
      );
      final sub = _submission(
        id: 99,
        attempt: 2,
        comments: [c1, c2],
        history: [
          _submission(id: 99, attempt: 1, submittedAt: DateTime.utc(2026, 11, 20)),
          _submission(id: 99, attempt: 2, submittedAt: DateTime.utc(2026, 12, 1)),
        ],
      );

      expect(latestSubmissionComment(sub)?.id, 2);
      expect(submissionAttempts(sub).map((a) => a.attempt).toList(), [2, 1]);
    });
  });
}
