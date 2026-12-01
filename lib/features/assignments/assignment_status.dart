import 'package:uomoe/core/uomoe_core.dart';

/// Display status of an assignment derived from its [Submission] (spec §6.5.2).
enum AssignmentStatus {
  notSubmitted,
  submitted,
  late,
  missing,
  graded,
  excused,
}

/// Computes the [AssignmentStatus] for [assignment] and [submission] using the
/// precedence: `excused > graded > missing > late > submitted > notSubmitted`.
AssignmentStatus statusOf(Assignment assignment, Submission? submission) {
  if (submission == null) {
    return AssignmentStatus.notSubmitted;
  }
  if (submission.excused) {
    return AssignmentStatus.excused;
  }

  final workflow = submission.workflowState?.trim().toLowerCase();
  final isGraded = workflow == 'graded' ||
      submission.gradedAt != null ||
      submission.score != null ||
      (submission.grade != null && submission.grade!.trim().isNotEmpty);
  if (isGraded) {
    return AssignmentStatus.graded;
  }

  if (submission.missing) {
    return AssignmentStatus.missing;
  }
  if (submission.late) {
    return AssignmentStatus.late;
  }

  final isSubmitted = submission.submittedAt != null ||
      workflow == 'submitted' ||
      workflow == 'pending_review' ||
      (submission.attempt != null && submission.attempt! > 0);
  if (isSubmitted) {
    return AssignmentStatus.submitted;
  }

  return AssignmentStatus.notSubmitted;
}

/// Supported submission modes for an assignment (spec §6.5.2).
enum SubmitAction {
  upload,
  text,
  url,
  openTool,
  none,
}

/// Resolves the ordered, de-duplicated list of [SubmitAction]s supported for
/// [assignment].
///
/// Maps `online_upload` → [SubmitAction.upload], `online_text_entry` →
/// [SubmitAction.text], `online_url` → [SubmitAction.url], `external_tool` or
/// New Quiz → [SubmitAction.openTool]. Assignments with `on_paper`, `none`,
/// `not_graded`, or no supported online types return `[SubmitAction.none]`.
List<SubmitAction> submitActionsFor(Assignment assignment) {
  final actions = <SubmitAction>[];
  void addUnique(SubmitAction action) {
    if (!actions.contains(action)) {
      actions.add(action);
    }
  }

  for (final rawType in assignment.submissionTypes) {
    switch (rawType.trim().toLowerCase()) {
      case 'online_upload':
        addUnique(SubmitAction.upload);
      case 'online_text_entry':
        addUnique(SubmitAction.text);
      case 'online_url':
        addUnique(SubmitAction.url);
      case 'external_tool':
        addUnique(SubmitAction.openTool);
    }
  }

  if (assignment.isNewQuiz || assignment.externalToolUrl != null) {
    addUnique(SubmitAction.openTool);
  }

  if (actions.isEmpty) {
    return const [SubmitAction.none];
  }
  return actions;
}

/// Section buckets for the course assignments list (spec §6.5).
enum AssignmentGroup {
  upcoming,
  past,
  noDueDate,
}

/// Groups [assignments] into Upcoming (`dueAt >= now`, ascending),
/// Past (`dueAt < now`, descending), and No due date (input order), omitting
/// empty groups.
List<(AssignmentGroup, List<Assignment>)> groupAssignments(
  List<Assignment> assignments,
  DateTime now,
) {
  final upcoming = <(int index, Assignment item)>[];
  final past = <(int index, Assignment item)>[];
  final undated = <Assignment>[];

  for (var i = 0; i < assignments.length; i++) {
    final assignment = assignments[i];
    final dueAt = assignment.dueAt;
    if (dueAt == null) {
      undated.add(assignment);
    } else if (dueAt.isBefore(now)) {
      past.add((i, assignment));
    } else {
      upcoming.add((i, assignment));
    }
  }

  upcoming.sort((a, b) {
    final cmp = a.$2.dueAt!.compareTo(b.$2.dueAt!);
    return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
  });
  past.sort((a, b) {
    final cmp = b.$2.dueAt!.compareTo(a.$2.dueAt!);
    return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
  });

  return [
    if (upcoming.isNotEmpty)
      (AssignmentGroup.upcoming, [for (final e in upcoming) e.$2]),
    if (past.isNotEmpty) (AssignmentGroup.past, [for (final e in past) e.$2]),
    if (undated.isNotEmpty) (AssignmentGroup.noDueDate, undated),
  ];
}

/// Validates and parses a user-entered submission URL.
///
/// Only `http` and `https` URLs with a non-empty host and no whitespace are
/// accepted.
Uri? parseSubmissionUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || RegExp(r'\s').hasMatch(trimmed)) {
    return null;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) {
    return null;
  }
  final scheme = uri.scheme.toLowerCase();
  if ((scheme != 'http' && scheme != 'https') || uri.host.isEmpty) {
    return null;
  }
  return uri;
}

/// Formats a byte count into a compact human-readable file size string.
String formatFileSize(int bytes) {
  if (bytes < 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  final gb = mb / 1024;
  return '${gb.toStringAsFixed(1)} GB';
}

/// Infers a valid MIME content type for [fileName] suitable for
/// `UploadSource.contentType`, falling back to `application/octet-stream`.
String mimeTypeForFileName(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) {
    return 'application/octet-stream';
  }
  final ext = fileName.substring(dot + 1).toLowerCase();
  return _extensionMimeTypes[ext] ?? 'application/octet-stream';
}

const Map<String, String> _extensionMimeTypes = {
  'pdf': 'application/pdf',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'csv': 'text/csv',
  'html': 'text/html',
  'htm': 'text/html',
  'json': 'application/json',
  'xml': 'application/xml',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx':
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'xls': 'application/vnd.ms-excel',
  'xlsx':
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'svg': 'image/svg+xml',
  'zip': 'application/zip',
  'gz': 'application/gzip',
  'tar': 'application/x-tar',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'py': 'text/x-python',
  'dart': 'text/plain',
  'java': 'text/x-java-source',
  'c': 'text/x-c',
  'cpp': 'text/x-c++src',
  'js': 'text/javascript',
  'ts': 'text/typescript',
};

/// Returns the most recent comment in [submission], or `null` if none exist.
SubmissionComment? latestSubmissionComment(Submission? submission) {
  if (submission == null || submission.comments.isEmpty) {
    return null;
  }
  SubmissionComment latest = submission.comments.first;
  for (var i = 1; i < submission.comments.length; i++) {
    final candidate = submission.comments[i];
    final latestTime = latest.createdAt;
    final candidateTime = candidate.createdAt;
    if (candidateTime != null &&
        (latestTime == null || !candidateTime.isBefore(latestTime))) {
      latest = candidate;
    } else if (candidateTime == null && latestTime == null) {
      latest = candidate;
    }
  }
  return latest;
}

/// Returns submission attempts sorted newest first (highest attempt number or
/// most recent `submittedAt` first).
///
/// Falls back to `[submission]` if `history` is empty and the submission is not
/// an unsubmitted placeholder.
List<Submission> submissionAttempts(Submission submission) {
  final raw = submission.history.isNotEmpty
      ? submission.history
      : _hasSubmissionActivity(submission)
          ? [submission]
          : const <Submission>[];

  if (raw.length <= 1) {
    return List<Submission>.unmodifiable(raw);
  }

  final indexed = <(int index, Submission item)>[
    for (var i = 0; i < raw.length; i++) (i, raw[i]),
  ];
  indexed.sort((a, b) {
    final attemptA = a.$2.attempt;
    final attemptB = b.$2.attempt;
    if (attemptA != null && attemptB != null && attemptA != attemptB) {
      return attemptB.compareTo(attemptA);
    }
    final dateA = a.$2.submittedAt;
    final dateB = b.$2.submittedAt;
    if (dateA != null && dateB != null) {
      final cmp = dateB.compareTo(dateA);
      if (cmp != 0) return cmp;
    }
    return b.$1.compareTo(a.$1);
  });

  return [for (final entry in indexed) entry.$2];
}

bool _hasSubmissionActivity(Submission s) {
  final workflow = s.workflowState?.trim().toLowerCase();
  return s.submittedAt != null ||
      s.gradedAt != null ||
      s.score != null ||
      (s.grade != null && s.grade!.trim().isNotEmpty) ||
      s.late ||
      s.missing ||
      s.excused ||
      (s.attempt != null && s.attempt! > 0) ||
      (workflow != null && workflow != 'unsubmitted');
}
