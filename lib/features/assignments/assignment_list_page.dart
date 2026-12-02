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
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Assignments list screen at `/courses/:cid/assignments` (spec §6.5).
///
/// Groups assignments into Upcoming (`due >= now`), Past (`due < now`), and
/// No due date, showing title, due time, and status chip on each row.
class AssignmentListPage extends ConsumerStatefulWidget {
  const AssignmentListPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<AssignmentListPage> createState() => _AssignmentListPageState();
}

class _AssignmentListPageState extends ConsumerState<AssignmentListPage> {
  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(assignmentsActionsProvider.notifier)
          .refreshList(widget.courseId);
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

    final assignmentsAsync = ref.watch(
      courseAssignmentsProvider(widget.courseId),
    );
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = assignmentsAsync.hasValue
        ? assignmentsAsync.requireValue
        : null;

    Future<void> handleRefresh() {
      return ref
          .read(assignmentsActionsProvider.notifier)
          .refreshList(widget.courseId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeAssignments),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<List<Assignment>>>(
        value: assignmentsAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final now = DateTime.now();
          final groups = groupAssignments(feed.data, now);

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: groups.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.assignment_outlined,
                          message: l10n.assignmentsEmpty,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _flattenedCount(groups),
                    itemBuilder: (context, index) {
                      final entry = _itemAt(groups, index);
                      return switch (entry) {
                        _GroupHeaderEntry(:final group) => Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                          child: Text(
                            _groupTitle(l10n, group),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _AssignmentRowEntry(
                          :final assignment,
                          :final showDivider,
                        ) =>
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _AssignmentListRow(
                                courseId: widget.courseId,
                                assignment: assignment,
                                now: now,
                                locale: locale,
                              ),
                              if (showDivider)
                                const Divider(height: 1, indent: 16),
                            ],
                          ),
                      };
                    },
                  ),
          );
        },
      ),
    );
  }
}

sealed class _ListEntry {
  const _ListEntry();
}

final class _GroupHeaderEntry extends _ListEntry {
  const _GroupHeaderEntry(this.group);

  final AssignmentGroup group;
}

final class _AssignmentRowEntry extends _ListEntry {
  const _AssignmentRowEntry(this.assignment, {required this.showDivider});

  final Assignment assignment;
  final bool showDivider;
}

int _flattenedCount(List<(AssignmentGroup, List<Assignment>)> groups) {
  var total = 0;
  for (final group in groups) {
    total += 1 + group.$2.length;
  }
  return total;
}

_ListEntry _itemAt(
  List<(AssignmentGroup, List<Assignment>)> groups,
  int index,
) {
  var cursor = index;
  for (final group in groups) {
    if (cursor == 0) {
      return _GroupHeaderEntry(group.$1);
    }
    cursor -= 1;
    final items = group.$2;
    if (cursor < items.length) {
      return _AssignmentRowEntry(
        items[cursor],
        showDivider: cursor < items.length - 1,
      );
    }
    cursor -= items.length;
  }
  throw RangeError.index(index, groups);
}

String _groupTitle(AppLocalizations l10n, AssignmentGroup group) {
  return switch (group) {
    AssignmentGroup.upcoming => l10n.assignmentsGroupUpcoming,
    AssignmentGroup.past => l10n.assignmentsGroupPast,
    AssignmentGroup.noDueDate => l10n.assignmentsGroupNoDueDate,
  };
}

class _AssignmentListRow extends StatelessWidget {
  const _AssignmentListRow({
    required this.courseId,
    required this.assignment,
    required this.now,
    required this.locale,
  });

  final int courseId;
  final Assignment assignment;
  final DateTime now;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final status = statusOf(assignment, assignment.submission);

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
            color: status == AssignmentStatus.missing
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      trailing: AssignmentStatusChip(status: status),
      onTap: () => unawaited(
        context.push('/courses/$courseId/assignments/${assignment.id}'),
      ),
    );
  }
}
