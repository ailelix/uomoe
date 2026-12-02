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
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/tabs/grades_logic.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Grades screen at `/courses/:cid/grades` (spec §6.5.4).
///
/// Displays the course's current total score and letter grade (or "Hidden by
/// teacher" when `Course.hideFinalGrades` is set), followed by a flat list of
/// all course assignments sorted by due date (undated last) with score/points
/// and status badge.
class GradesPage extends ConsumerStatefulWidget {
  const GradesPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<GradesPage> createState() => _GradesPageState();
}

class _GradesPageState extends ConsumerState<GradesPage> {
  Future<void> _handleRefresh() async {
    await Future.wait([
      ref
          .read(courseDetailActionsProvider.notifier)
          .refreshCourseDetail(widget.courseId),
      ref
          .read(assignmentsActionsProvider.notifier)
          .refreshList(widget.courseId),
    ]);
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await _handleRefresh();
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
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);

    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));
    final feedCourses = ref.watch(coursesFeedProvider).asData?.value.courses;
    final assignmentsAsync = ref.watch(
      courseAssignmentsProvider(widget.courseId),
    );
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final assignmentsSnapshot = assignmentsAsync.hasValue
        ? assignmentsAsync.requireValue
        : null;
    final courseSnapshot = courseAsync.asData?.value;

    Course? feedCourse;
    if (feedCourses != null) {
      for (final course in feedCourses) {
        if (course.id == widget.courseId) {
          feedCourse = course;
          break;
        }
      }
    }
    final detailCourse = courseSnapshot?.data;
    final hideFinalGrades =
        (detailCourse?.hideFinalGrades ?? false) ||
        (feedCourse?.hideFinalGrades ?? false);
    final currentScore = detailCourse?.currentScore ?? feedCourse?.currentScore;
    final currentGrade = detailCourse?.currentGrade ?? feedCourse?.currentGrade;
    final courseLoaded = detailCourse != null || feedCourse != null;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeGrades),
        actions: [RefreshButton(onRefresh: _handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<List<Assignment>>>(
        value: assignmentsAsync,
        isRefreshing:
            (assignmentsSnapshot?.isRefreshing ?? false) ||
            (courseSnapshot?.isRefreshing ?? false),
        cachedAt: assignmentsSnapshot?.updatedAt ?? courseSnapshot?.updatedAt,
        onRetry: _handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final sorted = sortAssignmentsByDueDate(feed.data);
          final now = DateTime.now();

          return PlatformRefresh(
            onRefresh: _handleRefresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: sorted.isEmpty ? 2 : sorted.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _CourseGradeHeaderCard(
                    loading: !courseLoaded && courseAsync.isLoading,
                    hideFinalGrades: hideFinalGrades,
                    currentScore: currentScore,
                    currentGrade: currentGrade,
                  );
                }

                if (sorted.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: EmptyState(
                      icon: Icons.grade_outlined,
                      message: l10n.assignmentsEmpty,
                    ),
                  );
                }

                final assignment = sorted[index - 1];
                final isLast = index == sorted.length;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _GradeAssignmentRow(
                      courseId: widget.courseId,
                      assignment: assignment,
                      now: now,
                      locale: locale,
                      theme: theme,
                      colorScheme: colorScheme,
                    ),
                    if (!isLast) const Divider(height: 1, indent: 16),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _CourseGradeHeaderCard extends StatelessWidget {
  const _CourseGradeHeaderCard({
    required this.loading,
    required this.hideFinalGrades,
    required this.currentScore,
    required this.currentGrade,
  });

  final bool loading;
  final bool hideFinalGrades;
  final double? currentScore;
  final String? currentGrade;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final totalSummary = formatCourseTotalGrade(
      currentScore: currentScore,
      currentGrade: currentGrade,
    );

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.gradesCurrentTotal,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (loading)
              const SizedBox(
                height: 28,
                width: 28,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (hideFinalGrades)
              Row(
                children: [
                  Icon(
                    Icons.visibility_off_outlined,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.gradesHiddenByTeacher,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              )
            else if (totalSummary != null)
              Text(
                totalSummary,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '–',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.gradesNotAvailable,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _GradeAssignmentRow extends StatelessWidget {
  const _GradeAssignmentRow({
    required this.courseId,
    required this.assignment,
    required this.now,
    required this.locale,
    required this.theme,
    required this.colorScheme,
  });

  final int courseId;
  final Assignment assignment;
  final DateTime now;
  final String locale;
  final ThemeData theme;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final badge = gradeRowStatusFor(assignment);
    final scoreText = formatAssignmentGradeScore(assignment);
    final dueLabel = assignment.dueAt != null
        ? l10n.assignmentDueAt(
            formatAssignmentDateTime(assignment.dueAt!, now, locale),
          )
        : l10n.assignmentNoDueDate;

    return ListTile(
      title: Text(
        assignment.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          dueLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: badge == GradeRowStatus.missing
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            scoreText,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: badge == GradeRowStatus.notGraded
                  ? colorScheme.onSurfaceVariant
                  : colorScheme.onSurface,
            ),
          ),
          if (badge != null) ...[
            const SizedBox(height: 4),
            _GradeStatusBadge(badge: badge),
          ],
        ],
      ),
      onTap: () => unawaited(
        context.push('/courses/$courseId/assignments/${assignment.id}'),
      ),
    );
  }
}

class _GradeStatusBadge extends StatelessWidget {
  const _GradeStatusBadge({required this.badge});

  final GradeRowStatus badge;

  @override
  Widget build(BuildContext context) {
    return switch (badge) {
      GradeRowStatus.late => const AssignmentStatusChip(
        status: AssignmentStatus.late,
      ),
      GradeRowStatus.missing => const AssignmentStatusChip(
        status: AssignmentStatus.missing,
      ),
      GradeRowStatus.excused => const AssignmentStatusChip(
        status: AssignmentStatus.excused,
      ),
      GradeRowStatus.notGraded => const _NotGradedChip(),
    };
  }
}

class _NotGradedChip extends StatelessWidget {
  const _NotGradedChip();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        l10n.gradesStatusNotGraded,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
