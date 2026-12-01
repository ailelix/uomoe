import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_ordering.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';

/// Settings sub-page for toggling visibility and reordering courses (spec §6.8).
class ManageCoursesPage extends ConsumerStatefulWidget {
  const ManageCoursesPage({super.key});

  @override
  ConsumerState<ManageCoursesPage> createState() => _ManageCoursesPageState();
}

class _ManageCoursesPageState extends ConsumerState<ManageCoursesPage> {
  /// Preserves the in-session visual order while the user toggles checkboxes or
  /// drags rows so rows do not jump away under the pointer. Reset on "Restore
  /// defaults" or when leaving the page.
  List<int>? _sessionOrderIds;

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref.read(coursesActionsProvider.notifier).refresh();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _confirmRestoreDefaults() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.manageCoursesRestoreConfirmTitle),
        content: Text(l10n.manageCoursesRestoreConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.manageCoursesRestoreDefaults),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await ref.read(appSettingsProvider.notifier).setCourseOverrides(const []);
    if (mounted) {
      setState(() => _sessionOrderIds = null);
    }
  }

  List<Course> _resolveDisplayedOrder(List<Course> defaultOrder) {
    final sessionIds = _sessionOrderIds;
    if (sessionIds == null) return defaultOrder;

    final byId = {for (final course in defaultOrder) course.id: course};
    final resolved = <Course>[];
    final seen = <int>{};

    for (final id in sessionIds) {
      final course = byId[id];
      if (course != null && seen.add(id)) {
        resolved.add(course);
      }
    }
    for (final course in defaultOrder) {
      if (seen.add(course.id)) {
        resolved.add(course);
      }
    }
    return resolved;
  }

  void _toggleCourse(
    List<Course> displayedOrder,
    Set<int> checkedIds,
    int courseId,
    bool checked,
  ) {
    final nextChecked = {...checkedIds};
    if (checked) {
      nextChecked.add(courseId);
    } else {
      nextChecked.remove(courseId);
    }

    setState(() {
      _sessionOrderIds = [for (final course in displayedOrder) course.id];
    });
    unawaited(
      ref
          .read(appSettingsProvider.notifier)
          .setCourseOverrides(overridesAfterEdit(displayedOrder, nextChecked)),
    );
  }

  void _reorderCourses(
    List<Course> displayedOrder,
    Set<int> checkedIds,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex == newIndex) return;

    final nextOrder = List<Course>.of(displayedOrder);
    final moved = nextOrder.removeAt(oldIndex);
    nextOrder.insert(newIndex, moved);

    setState(() {
      _sessionOrderIds = [for (final course in nextOrder) course.id];
    });
    unawaited(
      ref
          .read(appSettingsProvider.notifier)
          .setCourseOverrides(overridesAfterEdit(nextOrder, checkedIds)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final overrides = ref.watch(
      appSettingsProvider.select((s) => s.courseOverrides),
    );
    final coursesAsync = ref.watch(coursesFeedProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = coursesAsync.hasValue ? coursesAsync.requireValue : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeManageCourses),
        actions: [
          TextButton(
            onPressed: overrides.isEmpty ? null : _confirmRestoreDefaults,
            child: Text(l10n.manageCoursesRestoreDefaults),
          ),
        ],
      ),
      body: AsyncValueView<CoursesFeedSnapshot>(
        value: coursesAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: () => ref.read(coursesActionsProvider.notifier).refresh(),
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          if (feed.courses.isEmpty) {
            return EmptyState(
              icon: Icons.school_outlined,
              message: l10n.coursesEmpty,
            );
          }

          final visibleCourses = orderedVisibleCourses(
            all: feed.courses,
            favoriteIds: feed.favoriteIds,
            overrides: overrides,
          );
          final checkedIds = {for (final course in visibleCourses) course.id};
          final defaultOrder = orderedCoursesForManage(
            all: feed.courses,
            favoriteIds: feed.favoriteIds,
            overrides: overrides,
          );
          final displayedCourses = _resolveDisplayedOrder(defaultOrder);

          return LayoutBuilder(
            builder: (context, constraints) {
              const maxContentWidth = 720.0;
              final horizontalInset = constraints.maxWidth > maxContentWidth
                  ? (constraints.maxWidth - maxContentWidth) / 2
                  : 0.0;

              return ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: EdgeInsets.fromLTRB(
                  horizontalInset,
                  8,
                  horizontalInset,
                  24,
                ),
                itemCount: displayedCourses.length,
                onReorderItem: (oldIndex, newIndex) => _reorderCourses(
                  displayedCourses,
                  checkedIds,
                  oldIndex,
                  newIndex,
                ),
                itemBuilder: (context, index) {
                  final course = displayedCourses[index];
                  final isChecked = checkedIds.contains(course.id);
                  final subtitle = _courseSubtitle(course);

                  return Material(
                    key: ValueKey<int>(course.id),
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: Checkbox(
                        value: isChecked,
                        onChanged: (value) => _toggleCourse(
                          displayedCourses,
                          checkedIds,
                          course.id,
                          value ?? false,
                        ),
                      ),
                      title: Text(
                        course.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: subtitle != null
                          ? Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      trailing: ReorderableDragStartListener(
                        index: index,
                        child: Tooltip(
                          message: l10n.manageCoursesDragHint,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle),
                          ),
                        ),
                      ),
                      onTap: () => _toggleCourse(
                        displayedCourses,
                        checkedIds,
                        course.id,
                        !isChecked,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

String? _courseSubtitle(Course course) {
  final parts = <String>[];
  final code = course.courseCode?.trim();
  if (code != null && code.isNotEmpty) {
    parts.add(code);
  }
  final term = course.termName?.trim();
  if (term != null && term.isNotEmpty) {
    parts.add(term);
  }
  if (parts.isEmpty) return null;
  return parts.join(' · ');
}
