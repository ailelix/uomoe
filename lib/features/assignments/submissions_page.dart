import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_providers.dart';
import 'package:uomoe/features/assignments/assignment_status.dart';
import 'package:uomoe/features/assignments/assignment_widgets.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Assignment submission history and comments screen at
/// `/courses/:cid/assignments/:aid/submissions` (spec §6.5.2).
class SubmissionsPage extends ConsumerStatefulWidget {
  const SubmissionsPage({
    super.key,
    required this.courseId,
    required this.assignmentId,
  });

  final int courseId;
  final int assignmentId;

  @override
  ConsumerState<SubmissionsPage> createState() => _SubmissionsPageState();
}

class _SubmissionsPageState extends ConsumerState<SubmissionsPage> {
  CourseAssignmentKey get _key =>
      (courseId: widget.courseId, assignmentId: widget.assignmentId);

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(assignmentsActionsProvider.notifier)
          .refreshSubmissions(widget.courseId, widget.assignmentId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final submissionAsync = ref.watch(mySubmissionProvider(_key));
    final assignment = ref
        .watch(assignmentDetailProvider(_key))
        .asData
        ?.value
        .data;
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = submissionAsync.hasValue
        ? submissionAsync.requireValue
        : null;

    Future<void> handleRefresh() {
      return ref
          .read(assignmentsActionsProvider.notifier)
          .refreshSubmissions(widget.courseId, widget.assignmentId);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeSubmissions),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<Submission>>(
        value: submissionAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final submission = feed.data;
          final attempts = submissionAttempts(submission);
          final comments = submission.comments;
          final now = DateTime.now();

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: attempts.isEmpty && comments.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.history,
                          message: l10n.submissionsEmpty,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        l10n.submissionsAttemptsSection,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (attempts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            l10n.submissionsEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        for (final attempt in attempts) ...[
                          _AttemptCard(
                            attempt: attempt,
                            assignment: assignment,
                            now: now,
                            locale: locale,
                          ),
                          const SizedBox(height: 10),
                        ],
                      const SizedBox(height: 12),
                      Text(
                        l10n.submissionsCommentsSection,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (comments.isEmpty)
                        Text(
                          l10n.submissionsCommentsEmpty,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        )
                      else
                        for (final comment in comments) ...[
                          _CommentCard(
                            comment: comment,
                            now: now,
                            locale: locale,
                          ),
                          const SizedBox(height: 10),
                        ],
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _AttemptCard extends StatelessWidget {
  const _AttemptCard({
    required this.attempt,
    required this.assignment,
    required this.now,
    required this.locale,
  });

  final Submission attempt;
  final Assignment? assignment;
  final DateTime now;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final title = attempt.attempt != null
        ? l10n.submissionAttemptNumber(attempt.attempt!)
        : l10n.submissionAttemptUnnumbered;

    final submittedLabel = attempt.submittedAt != null
        ? l10n.submissionSubmittedAt(
            formatAssignmentDateTime(attempt.submittedAt!, now, locale),
          )
        : l10n.submissionNotSubmitted;

    final gradeText = formatSubmissionGrade(
      l10n,
      score: attempt.score,
      grade: attempt.grade,
      pointsPossible: assignment?.pointsPossible,
    );

    final effectiveAssignment =
        assignment ?? Assignment(id: attempt.assignmentId ?? 0, name: '');
    final primaryStatus = statusOf(effectiveAssignment, attempt);

    final chips = <AssignmentStatus>[
      primaryStatus,
      if (attempt.late && primaryStatus != AssignmentStatus.late)
        AssignmentStatus.late,
      if (attempt.missing && primaryStatus != AssignmentStatus.missing)
        AssignmentStatus.missing,
      if (attempt.excused && primaryStatus != AssignmentStatus.excused)
        AssignmentStatus.excused,
    ];

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
                Text(
                  gradeText ?? l10n.submissionPendingGrade,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: gradeText != null
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              submittedLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final chipStatus in chips)
                  AssignmentStatusChip(status: chipStatus),
              ],
            ),
            if (attempt.url != null) ...[
              const SizedBox(height: 8),
              Text(
                attempt.url.toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ],
            if (attempt.attachments.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final file in attempt.attachments)
                    ActionChip(
                      avatar: const Icon(Icons.attach_file, size: 16),
                      label: Text(
                        file.displayName,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () =>
                          unawaited(context.push('/files/${file.id}')),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({
    required this.comment,
    required this.now,
    required this.locale,
  });

  final SubmissionComment comment;
  final DateTime now;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final author = comment.authorName?.trim().isNotEmpty == true
        ? comment.authorName!.trim()
        : l10n.submissionCommentUnknownAuthor;

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    author,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (comment.createdAt != null)
                  Text(
                    formatAssignmentDateTime(comment.createdAt!, now, locale),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (comment.comment.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(comment.comment.trim(), style: theme.textTheme.bodyMedium),
            ],
            if (comment.attachments.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final file in comment.attachments)
                    ActionChip(
                      avatar: const Icon(Icons.attach_file, size: 16),
                      label: Text(
                        file.displayName,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () =>
                          unawaited(context.push('/files/${file.id}')),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
