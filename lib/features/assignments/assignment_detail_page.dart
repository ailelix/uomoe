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
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';

/// Assignment detail screen at `/courses/:cid/assignments/:aid` (spec §6.5.2).
class AssignmentDetailPage extends ConsumerStatefulWidget {
  const AssignmentDetailPage({
    super.key,
    required this.courseId,
    required this.assignmentId,
    this.moduleItemId,
  });

  final int courseId;
  final int assignmentId;
  final int? moduleItemId;

  @override
  ConsumerState<AssignmentDetailPage> createState() =>
      _AssignmentDetailPageState();
}

class _AssignmentDetailPageState extends ConsumerState<AssignmentDetailPage> {
  bool _openingInBrowser = false;
  bool _launchingTool = false;

  CourseAssignmentKey get _key => (
    courseId: widget.courseId,
    assignmentId: widget.assignmentId,
  );

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(assignmentsActionsProvider.notifier)
          .refreshDetail(widget.courseId, widget.assignmentId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Uri _webUrlForAssignment(Assignment? assignment) {
    final url = assignment?.htmlUrl;
    if (url != null && url.hasScheme) {
      return url;
    }
    return Uri.https(
      defaultCanvasHost,
      '/courses/${widget.courseId}/assignments/${widget.assignmentId}',
    );
  }

  Future<void> _openInBrowser(Assignment? assignment) async {
    if (_openingInBrowser) return;
    setState(() => _openingInBrowser = true);
    try {
      await openLinkTarget(
        context,
        ref,
        CanvasWeb(_webUrlForAssignment(assignment)),
      );
    } finally {
      if (mounted) {
        setState(() => _openingInBrowser = false);
      }
    }
  }

  Future<void> _openExternalTool(Assignment assignment) async {
    if (_launchingTool) return;
    setState(() => _launchingTool = true);
    try {
      final launchUrl = await ref
          .read(canvasClientProvider)
          .assignments
          .externalToolLaunchUrl(
            courseId: widget.courseId,
            assignment: assignment,
          );
      if (!mounted) return;
      unawaited(context.push('/web', extra: launchUrl));
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(localizedAssignmentError(l10n, error))),
        );
    } finally {
      if (mounted) {
        setState(() => _launchingTool = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final assignmentAsync = ref.watch(assignmentDetailProvider(_key));
    final submissionAsync = ref.watch(mySubmissionProvider(_key));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final assignmentSnapshot = assignmentAsync.hasValue
        ? assignmentAsync.requireValue
        : null;
    final submissionSnapshot = submissionAsync.asData?.value;
    final loadedAssignment = assignmentSnapshot?.data;

    final appBarTitle =
        loadedAssignment != null && loadedAssignment.name.trim().isNotEmpty
        ? loadedAssignment.name.trim()
        : l10n.routeAssignmentDetail;

    Future<void> handleRefresh() {
      return ref
          .read(assignmentsActionsProvider.notifier)
          .refreshDetail(widget.courseId, widget.assignmentId);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          appBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: l10n.openInBrowser,
            onPressed: _openingInBrowser
                ? null
                : () => unawaited(_openInBrowser(loadedAssignment)),
            icon: _openingInBrowser
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.open_in_browser),
          ),
        ],
      ),
      body: AsyncValueView<StreamSnapshot<Assignment>>(
        value: assignmentAsync,
        isRefreshing:
            (assignmentSnapshot?.isRefreshing ?? false) ||
            (submissionSnapshot?.isRefreshing ?? false),
        cachedAt: assignmentSnapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final assignment = feed.data;
          final submission = submissionSnapshot?.data ?? assignment.submission;
          final status = statusOf(assignment, submission);
          final now = DateTime.now();
          final description = assignment.descriptionHtml?.trim();
          final hasHistoryOrComments =
              submission != null &&
              (status != AssignmentStatus.notSubmitted ||
                  submission.comments.isNotEmpty ||
                  submission.history.isNotEmpty);

          return RefreshIndicator(
            onRefresh: handleRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          assignment.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: AssignmentStatusChip(status: status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _MetaItem(
                        icon: Icons.event_outlined,
                        label: assignment.dueAt != null
                            ? l10n.assignmentDueAt(
                                formatAssignmentDateTime(
                                  assignment.dueAt!,
                                  now,
                                  locale,
                                ),
                              )
                            : l10n.assignmentNoDueDate,
                      ),
                      _MetaItem(
                        icon: Icons.grade_outlined,
                        label: assignment.pointsPossible != null
                            ? l10n.assignmentPoints(
                                formatAssignmentPoints(
                                  assignment.pointsPossible!,
                                ),
                              )
                            : l10n.assignmentNotGraded,
                      ),
                    ],
                  ),
                  if (status == AssignmentStatus.graded &&
                      submission != null) ...[
                    const SizedBox(height: 16),
                    _GradeSummaryCard(
                      assignment: assignment,
                      submission: submission,
                      onTap: () => unawaited(
                        context.push(
                          '/courses/${widget.courseId}/assignments/${widget.assignmentId}/submissions',
                        ),
                      ),
                    ),
                  ] else if (hasHistoryOrComments) ...[
                    const SizedBox(height: 16),
                    Card.outlined(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(
                          Icons.history,
                          color: colorScheme.primary,
                        ),
                        title: Text(l10n.assignmentViewSubmissions),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => unawaited(
                          context.push(
                            '/courses/${widget.courseId}/assignments/${widget.assignmentId}/submissions',
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  if (description != null && description.isNotEmpty)
                    CanvasHtml(
                      html: assignment.descriptionHtml!,
                      courseId: widget.courseId,
                    )
                  else
                    Text(
                      l10n.assignmentNoDescription,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 16),
                  ModuleSequenceBar(
                    courseId: widget.courseId,
                    moduleItemId: widget.moduleItemId,
                    asset: ModuleAsset(
                      type: 'assignment',
                      contentId: widget.assignmentId,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: loadedAssignment == null
          ? null
          : _AssignmentBottomBar(
              assignment: loadedAssignment,
              isLaunchingTool: _launchingTool,
              onSubmit: () => unawaited(
                context.push(
                  '/courses/${widget.courseId}/assignments/${widget.assignmentId}/submit',
                ),
              ),
              onOpenTool: () => unawaited(_openExternalTool(loadedAssignment)),
            ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _GradeSummaryCard extends StatelessWidget {
  const _GradeSummaryCard({
    required this.assignment,
    required this.submission,
    required this.onTap,
  });

  final Assignment assignment;
  final Submission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final gradeText =
        formatSubmissionGrade(
          l10n,
          score: submission.score,
          grade: submission.grade,
          pointsPossible: assignment.pointsPossible,
        ) ??
        l10n.assignmentStatusGraded;
    final latestComment = latestSubmissionComment(submission);

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.assignmentGradeCardTitle,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      gradeText,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (latestComment != null &&
                        latestComment.comment.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        latestComment.authorName?.trim().isNotEmpty == true
                            ? '${latestComment.authorName!.trim()}: ${latestComment.comment.trim()}'
                            : '${l10n.assignmentLatestComment}: ${latestComment.comment.trim()}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignmentBottomBar extends StatelessWidget {
  const _AssignmentBottomBar({
    required this.assignment,
    required this.isLaunchingTool,
    required this.onSubmit,
    required this.onOpenTool,
  });

  final Assignment assignment;
  final bool isLaunchingTool;
  final VoidCallback onSubmit;
  final VoidCallback onOpenTool;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final actions = submitActionsFor(assignment);

    final Widget button;
    if (actions.length == 1 && actions.first == SubmitAction.none) {
      button = FilledButton(
        onPressed: null,
        child: Text(l10n.assignmentNoOnlineSubmission),
      );
    } else if (actions.length == 1 && actions.first == SubmitAction.openTool) {
      final label = assignment.isNewQuiz
          ? l10n.assignmentOpenQuizAction
          : l10n.assignmentOpenToolAction;
      button = FilledButton.icon(
        onPressed: isLaunchingTool ? null : onOpenTool,
        icon: isLaunchingTool
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.open_in_new),
        label: Text(label),
      );
    } else {
      button = FilledButton.icon(
        onPressed: onSubmit,
        icon: const Icon(Icons.upload_file),
        label: Text(l10n.assignmentSubmitAction),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: button,
          ),
        ),
      ),
    );
  }
}
