import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_ordering.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/segmented_toggle.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/unread_dot.dart';

/// Top-level Course list page with List/Card toggle, colour blocks, and lazy
/// unread indicators (spec §6.4, §6.11). Grades are intentionally never shown.
class CourseListPage extends ConsumerStatefulWidget {
  const CourseListPage({super.key});

  @override
  ConsumerState<CourseListPage> createState() => _CourseListPageState();
}

class _CourseListPageState extends ConsumerState<CourseListPage> {
  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref.read(coursesActionsProvider.notifier).refresh();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _setLayout(CourseLayout layout) async {
    await ref.read(appSettingsProvider.notifier).setCourseLayout(layout);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final layout = ref.watch(appSettingsProvider.select((s) => s.courseLayout));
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
    final feedData = coursesAsync.asData?.value;
    final visibleCourseIds = feedData == null
        ? const <int>{}
        : orderedVisibleCourses(
            all: feedData.courses,
            favoriteIds: feedData.favoriteIds,
            overrides: overrides,
          ).map((course) => course.id).toSet();

    Future<void> handleRefresh() {
      return ref
          .read(coursesActionsProvider.notifier)
          .refresh(visibleCourseIds: visibleCourseIds);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navCourses),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<CoursesFeedSnapshot>(
        value: coursesAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: () => ref.read(coursesActionsProvider.notifier).refresh(),
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final visibleCourses = orderedVisibleCourses(
            all: feed.courses,
            favoriteIds: feed.favoriteIds,
            overrides: overrides,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedToggle<CourseLayout>(
                  selected: layout,
                  onChanged: (next) => unawaited(_setLayout(next)),
                  options: [
                    SegmentedToggleOption(
                      value: CourseLayout.list,
                      label: l10n.coursesLayoutList,
                      icon: Icons.view_list_outlined,
                    ),
                    SegmentedToggleOption(
                      value: CourseLayout.card,
                      label: l10n.coursesLayoutCard,
                      icon: Icons.grid_view_outlined,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PlatformRefresh(
                  onRefresh: handleRefresh,
                  child: visibleCourses.isEmpty
                      ? _EmptyCoursesScrollView(
                          hasAnyCourses: feed.courses.isNotEmpty,
                        )
                      : switch (layout) {
                          CourseLayout.list => _CourseListView(
                            courses: visibleCourses,
                          ),
                          CourseLayout.card => _CourseCardGridView(
                            courses: visibleCourses,
                          ),
                        },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyCoursesScrollView extends StatelessWidget {
  const _EmptyCoursesScrollView({required this.hasAnyCourses});

  final bool hasAnyCourses;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: EmptyState(
            icon: hasAnyCourses
                ? Icons.visibility_off_outlined
                : Icons.school_outlined,
            message: hasAnyCourses ? l10n.coursesAllHidden : l10n.coursesEmpty,
            action: hasAnyCourses
                ? FilledButton.tonal(
                    onPressed: () => context.go('/settings/courses'),
                    child: Text(l10n.routeManageCourses),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _CourseListView extends StatelessWidget {
  const _CourseListView({required this.courses});

  final List<Course> courses;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: courses.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) => _CourseListRow(course: courses[index]),
    );
  }
}

class _CourseListRow extends StatelessWidget {
  const _CourseListRow({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = _courseContainerColors(colorScheme, course.id);
    final code = _trimmedOrNull(course.courseCode);
    final term = _trimmedOrNull(course.termName);

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.school_outlined, size: 20, color: colors.foreground),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (code != null)
            Text(
              code,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
              ),
            ),
          Text(course.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
      subtitle: term != null
          ? Text(
              term,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CourseUnreadDot(courseId: course.id),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
        ],
      ),
      onTap: () => context.go('/courses/${course.id}'),
    );
  }
}

class _CourseCardGridView extends StatelessWidget {
  const _CourseCardGridView({required this.courses});

  final List<Course> courses;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);
    const headerHeight = 96.0;
    final textAreaHeight = (88.0 * textScale).ceilToDouble();
    final cardExtent = headerHeight + textAreaHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _cardGridColumnCount(constraints.maxWidth);
        return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: cardExtent,
          ),
          itemCount: courses.length,
          itemBuilder: (context, index) =>
              _CourseCard(course: courses[index], headerHeight: headerHeight),
        );
      },
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.headerHeight});

  final Course course;
  final double headerHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final code = _trimmedOrNull(course.courseCode);

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/courses/${course.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: headerHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _CourseBannerMedia(course: course),
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: _CourseCardUnreadBadge(courseId: course.id),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (code != null) ...[
                      Text(
                        code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Expanded(
                      child: Text(
                        course.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseBannerMedia extends ConsumerWidget {
  const _CourseBannerMedia({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final colors = _courseContainerColors(colorScheme, course.id);
    final fallback = _CourseColorBlock(
      background: colors.background,
      foreground: colors.foreground,
    );

    final imageUri = course.imageUrl;
    if (imageUri == null) return fallback;
    final scheme = imageUri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return fallback;

    final isCanvasHost = imageUri.host.toLowerCase() == defaultCanvasHost;
    Map<String, String>? headers;
    var effectiveUrl = imageUri.toString();

    if (isCanvasHost) {
      effectiveUrl = imageUri.replace(scheme: 'https').toString();
      final tokenAsync = ref.watch(canvasAccessTokenProvider);
      final token = tokenAsync.whenOrNull(data: (t) => t);
      if (token != null && token.isNotEmpty) {
        headers = {'Authorization': 'Bearer $token'};
      } else if (tokenAsync.isLoading) {
        return fallback;
      }
    }

    return Image.network(
      effectiveUrl,
      headers: headers,
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return child;
        }
        return fallback;
      },
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _CourseColorBlock extends StatelessWidget {
  const _CourseColorBlock({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: background,
      child: Center(
        child: Icon(
          Icons.school_outlined,
          size: 36,
          color: foreground.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _CourseUnreadDot extends ConsumerWidget {
  const _CourseUnreadDot({required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadAsync = ref.watch(courseUnreadProvider(courseId));
    final hasUnread = unreadAsync.whenOrNull(data: (u) => u.total > 0) ?? false;
    return UnreadDot(visible: hasUnread);
  }
}

class _CourseCardUnreadBadge extends ConsumerWidget {
  const _CourseCardUnreadBadge({required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadAsync = ref.watch(courseUnreadProvider(courseId));
    final hasUnread = unreadAsync.whenOrNull(data: (u) => u.total > 0) ?? false;
    if (!hasUnread) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.9),
        shape: BoxShape.circle,
      ),
      child: const UnreadDot(visible: true, size: 8),
    );
  }
}

({Color background, Color foreground}) _courseContainerColors(
  ColorScheme colorScheme,
  int courseId,
) {
  final palette = [
    (
      background: colorScheme.primaryContainer,
      foreground: colorScheme.onPrimaryContainer,
    ),
    (
      background: colorScheme.secondaryContainer,
      foreground: colorScheme.onSecondaryContainer,
    ),
    (
      background: colorScheme.tertiaryContainer,
      foreground: colorScheme.onTertiaryContainer,
    ),
    (
      background: colorScheme.surfaceContainerHighest,
      foreground: colorScheme.onSurfaceVariant,
    ),
  ];
  return palette[courseId % palette.length];
}

int _cardGridColumnCount(double width) {
  if (width < 360) return 1;
  if (width < 640) return 2;
  if (width < 960) return 3;
  return 4;
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}
