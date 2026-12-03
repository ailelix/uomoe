import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/todo/todo_grouping.dart';
import 'package:uomoe/features/todo/todo_providers.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Top-level Todo page showing Canvas planner items grouped by due date
/// (spec §6.3).
class TodoPage extends ConsumerStatefulWidget {
  const TodoPage({super.key});

  @override
  ConsumerState<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends ConsumerState<TodoPage> {
  static const _menuShowCompleted = 'show_completed';

  String? _openingItemKey;
  final Map<String, PlannerOverride> _pendingDismissOverrides = {};

  /// Groups whose items are hidden. Overdue starts collapsed; state is
  /// intentionally in-memory only.
  final Set<TodoGroup> _collapsedGroups = {TodoGroup.overdue};

  void _toggleGroup(TodoGroup group) {
    setState(() {
      if (!_collapsedGroups.add(group)) {
        _collapsedGroups.remove(group);
      }
    });
  }

  Future<void> _refresh() {
    return ref.read(todoActionsProvider.notifier).refresh();
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref.read(todoActionsProvider.notifier).refresh();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _toggleShowCompleted(bool current) async {
    await ref
        .read(appSettingsProvider.notifier)
        .setShowCompletedTodos(!current);
  }

  Future<bool> _confirmSwipe(
    PlannerItem item, {
    required bool currentlyCompleted,
    required bool showCompleted,
  }) async {
    final targetComplete = !currentlyCompleted;
    final key = todoItemKey(item);
    try {
      if (!showCompleted && targetComplete) {
        final override = await ref
            .read(todoActionsProvider.notifier)
            .markComplete(item, complete: true, applyOptimistic: false);
        _pendingDismissOverrides[key] = override;
        return true;
      }

      final override = await ref
          .read(todoActionsProvider.notifier)
          .markComplete(item, complete: targetComplete, applyOptimistic: true);
      if (mounted) {
        _showCompletionSnackBar(
          item: withPlannerOverride(item, override),
          markedComplete: targetComplete,
        );
      }
      return false;
    } catch (error) {
      if (mounted) {
        _showErrorSnackBar(error);
      }
      return false;
    }
  }

  void _onDismissed(PlannerItem item) {
    final key = todoItemKey(item);
    final override = _pendingDismissOverrides.remove(key);
    if (override == null) return;

    ref
        .read(todoActionsProvider.notifier)
        .commitOptimisticOverride(item, override);
    _showCompletionSnackBar(
      item: withPlannerOverride(item, override),
      markedComplete: true,
    );
  }

  void _showCompletionSnackBar({
    required PlannerItem item,
    required bool markedComplete,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            markedComplete
                ? l10n.todoMarkedComplete
                : l10n.todoMarkedIncomplete,
          ),
          action: SnackBarAction(
            label: l10n.todoUndo,
            onPressed: () {
              unawaited(_undoCompletion(item, targetComplete: !markedComplete));
            },
          ),
        ),
      );
  }

  Future<void> _undoCompletion(
    PlannerItem item, {
    required bool targetComplete,
  }) async {
    try {
      await ref
          .read(todoActionsProvider.notifier)
          .markComplete(item, complete: targetComplete, applyOptimistic: true);
    } catch (error) {
      if (mounted) {
        _showErrorSnackBar(error);
      }
    }
  }

  Future<void> _onTapItem(PlannerItem item) async {
    if (_openingItemKey != null) return;

    final type = item.plannableType.toLowerCase();
    final courseId = item.courseId;
    final plannableId = item.plannableId;

    if (type == 'discussion_topic' || type == 'discussion') {
      if (courseId != null && plannableId > 0) {
        final location = '/courses/$courseId/discussions/$plannableId';
        final anonymous = anonymousDiscussionWebTarget(ref, location);
        if (anonymous != null) {
          unawaited(openLinkTarget(context, ref, anonymous));
        } else {
          unawaited(context.push(location));
        }
        return;
      }
      await _openHtmlFallback(item);
      return;
    }

    if (type == 'assignment') {
      if (courseId == null || plannableId <= 0) {
        await _openHtmlFallback(item);
        return;
      }
      final key = todoItemKey(item);
      setState(() => _openingItemKey = key);
      try {
        final assignments = ref.read(canvasClientProvider).assignments;
        final assignment = await assignments
            .watchAssignment(courseId, plannableId)
            .last;
        if (!mounted) return;

        if (assignment.isExternalTool || assignment.isNewQuiz) {
          final launchUrl = await assignments.externalToolLaunchUrl(
            courseId: courseId,
            assignment: assignment,
          );
          if (!mounted) return;
          unawaited(context.push('/web', extra: launchUrl));
        } else {
          unawaited(
            context.push('/courses/$courseId/assignments/$plannableId'),
          );
        }
      } catch (error) {
        if (!mounted) return;
        _showErrorSnackBar(error);
      } finally {
        if (mounted) {
          setState(() => _openingItemKey = null);
        }
      }
      return;
    }

    await _openHtmlFallback(item);
  }

  Future<void> _openHtmlFallback(PlannerItem item) async {
    final url = _resolveCanvasHtmlUrl(item.htmlUrl);
    if (url == null) {
      final l10n = AppLocalizations.of(context)!;
      _showSnackBarMessage(l10n.errorOpenLink);
      return;
    }
    final key = todoItemKey(item);
    setState(() => _openingItemKey = key);
    try {
      await openLinkTarget(context, ref, CanvasWeb(url));
    } finally {
      if (mounted) {
        setState(() => _openingItemKey = null);
      }
    }
  }

  void _showErrorSnackBar(Object error) {
    final l10n = AppLocalizations.of(context)!;
    final message = switch (error) {
      NeedsLoginException() => l10n.errorNeedsLogin,
      OfflineException() => l10n.errorOffline,
      ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
        statusCode,
      ),
      ServiceFailureException() => l10n.errorServiceFailure,
      _ => l10n.errorUnknown,
    };
    _showSnackBarMessage(message);
  }

  void _showSnackBarMessage(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<PlannerItem> _applyOptimisticOverrides(
    TodoFeedSnapshot snapshot,
    Map<String, PendingTodoOverride> overrides,
  ) {
    if (overrides.isEmpty) return snapshot.items;
    return [
      for (final item in snapshot.items)
        if (overrides[todoItemKey(item)] case final pending?
            when !pending.appliedAt.isBefore(snapshot.startedAt))
          withPlannerOverride(item, pending.override)
        else
          item,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final showCompleted = ref.watch(
      appSettingsProvider.select((s) => s.showCompletedTodos),
    );
    final plannerAsync = ref.watch(todoPlannerProvider);
    final pendingOverrides = ref.watch(todoActionsProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = plannerAsync.hasValue ? plannerAsync.requireValue : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navTodo),
        actions: [
          RefreshButton(onRefresh: _refresh),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == _menuShowCompleted) {
                unawaited(_toggleShowCompleted(showCompleted));
              }
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem<String>(
                value: _menuShowCompleted,
                checked: showCompleted,
                child: Text(l10n.todoShowCompleted),
              ),
            ],
          ),
        ],
      ),
      body: AsyncValueView<TodoFeedSnapshot>(
        value: plannerAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: _refresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final now = DateTime.now();
          final items = _applyOptimisticOverrides(feed, pendingOverrides);
          final groups = groupTodos(items, now, showCompleted: showCompleted);

          return PlatformRefresh(
            onRefresh: _refresh,
            child: groups.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.check_circle_outline,
                          message: l10n.todoEmpty,
                        ),
                      ),
                    ),
                  )
                : _buildGroupedList(
                    context,
                    groups: groups,
                    now: now,
                    showCompleted: showCompleted,
                  ),
          );
        },
      ),
    );
  }

  Widget _buildGroupedList(
    BuildContext context, {
    required List<(TodoGroup, List<PlannerItem>)> groups,
    required DateTime now,
    required bool showCompleted,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final counts = {for (final (group, items) in groups) group: items.length};
    final rows = <_TodoListEntry>[];
    for (final (group, groupItems) in groups) {
      rows.add(_GroupHeaderEntry(group));
      if (_collapsedGroups.contains(group)) continue;
      for (final item in groupItems) {
        rows.add(_TodoItemEntry(group, item));
      }
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final entry = rows[index];
        return switch (entry) {
          _GroupHeaderEntry(:final group) => _TodoGroupHeader(
            title: _groupLabel(l10n, group),
            isOverdue: group == TodoGroup.overdue,
            count: counts[group] ?? 0,
            collapsed: _collapsedGroups.contains(group),
            onToggle: () => _toggleGroup(group),
          ),
          _TodoItemEntry(:final group, :final item) => _buildTodoRow(
            context,
            group: group,
            item: item,
            now: now,
            showCompleted: showCompleted,
          ),
        };
      },
    );
  }

  Widget _buildTodoRow(
    BuildContext context, {
    required TodoGroup group,
    required PlannerItem item,
    required DateTime now,
    required bool showCompleted,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final completed = isTodoCompleted(item);
    final isOverdue = group == TodoGroup.overdue;
    final itemKey = todoItemKey(item);
    final isOpening = _openingItemKey == itemKey;
    final courseName = item.contextName?.trim();
    final hasCourseName = courseName != null && courseName.isNotEmpty;
    final dueLabel = item.plannableDate == null
        ? null
        : _formatDueTime(
            item.plannableDate!.toLocal(),
            group: group,
            now: now,
            locale: locale,
          );

    final swipeBgColor = completed
        ? colorScheme.secondaryContainer
        : colorScheme.primaryContainer;
    final swipeIconColor = completed
        ? colorScheme.onSecondaryContainer
        : colorScheme.onPrimaryContainer;
    final swipeIcon = completed ? Icons.undo : Icons.check;

    final tile = ListTile(
      leading: Icon(
        _iconForPlannableType(item.plannableType),
        color: completed
            ? colorScheme.onSurfaceVariant
            : (isOverdue ? colorScheme.error : colorScheme.onSurfaceVariant),
      ),
      title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: hasCourseName
          ? Text(courseName, maxLines: 1, overflow: TextOverflow.ellipsis)
          : null,
      trailing: isOpening
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : (dueLabel != null
                ? Text(
                    dueLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isOverdue && !completed
                          ? colorScheme.error
                          : colorScheme.onSurfaceVariant,
                      fontWeight: isOverdue && !completed
                          ? FontWeight.w600
                          : null,
                    ),
                  )
                : null),
      onTap: () => unawaited(_onTapItem(item)),
    );

    return Dismissible(
      key: ValueKey('todo:$itemKey'),
      direction: DismissDirection.startToEnd,
      background: Container(
        color: swipeBgColor,
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(swipeIcon, color: swipeIconColor),
      ),
      confirmDismiss: (_) => _confirmSwipe(
        item,
        currentlyCompleted: completed,
        showCompleted: showCompleted,
      ),
      onDismissed: (_) => _onDismissed(item),
      child: completed ? Opacity(opacity: 0.5, child: tile) : tile,
    );
  }
}

sealed class _TodoListEntry {
  const _TodoListEntry();
}

final class _GroupHeaderEntry extends _TodoListEntry {
  const _GroupHeaderEntry(this.group);

  final TodoGroup group;
}

final class _TodoItemEntry extends _TodoListEntry {
  const _TodoItemEntry(this.group, this.item);

  final TodoGroup group;
  final PlannerItem item;
}

class _TodoGroupHeader extends StatelessWidget {
  const _TodoGroupHeader({
    required this.title,
    required this.isOverdue,
    required this.count,
    required this.collapsed,
    required this.onToggle,
  });

  final String title;
  final bool isOverdue;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = isOverdue ? colorScheme.error : colorScheme.primary;
    final label = collapsed
        ? AppLocalizations.of(context)!.todoGroupWithCount(title, count)
        : title;

    return Semantics(
      button: true,
      expanded: !collapsed,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 4),
          child: Row(
            children: [
              Icon(
                collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 20,
                color: color,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _groupLabel(AppLocalizations l10n, TodoGroup group) {
  return switch (group) {
    TodoGroup.overdue => l10n.todoGroupOverdue,
    TodoGroup.today => l10n.todoGroupToday,
    TodoGroup.tomorrow => l10n.todoGroupTomorrow,
    TodoGroup.thisWeek => l10n.todoGroupThisWeek,
    TodoGroup.later => l10n.todoGroupLater,
  };
}

IconData _iconForPlannableType(String plannableType) {
  return switch (plannableType.toLowerCase()) {
    'assignment' => Icons.assignment,
    'quiz' => Icons.quiz,
    'discussion_topic' || 'discussion' => Icons.forum,
    _ => Icons.event_note,
  };
}

String _formatDueTime(
  DateTime localDue, {
  required TodoGroup group,
  required DateTime now,
  required String locale,
}) {
  return switch (group) {
    TodoGroup.today ||
    TodoGroup.tomorrow => DateFormat.Hm(locale).format(localDue),
    TodoGroup.thisWeek => DateFormat.E(locale).add_Hm().format(localDue),
    TodoGroup.overdue || TodoGroup.later =>
      localDue.year == now.year
          ? DateFormat.MMMd(locale).add_Hm().format(localDue)
          : DateFormat.yMMMd(locale).add_Hm().format(localDue),
  };
}

Uri? _resolveCanvasHtmlUrl(Uri? htmlUrl) {
  if (htmlUrl == null) return null;
  if (!htmlUrl.hasScheme) {
    if (!htmlUrl.hasAuthority &&
        htmlUrl.path.isEmpty &&
        htmlUrl.query.isEmpty) {
      return null;
    }
    return Uri.https(defaultCanvasHost, '/').resolveUri(htmlUrl);
  }
  final scheme = htmlUrl.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  return htmlUrl;
}
