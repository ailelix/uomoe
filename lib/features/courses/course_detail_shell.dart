import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/course_tab_target.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/window_size.dart';

/// Exposes whether the enclosing [CourseDetailShell] is currently rendering
/// its expanded two-pane layout so top-level tab pages can suppress redundant
/// back buttons in the detail pane.
class CourseDetailPaneScope extends InheritedWidget {
  const CourseDetailPaneScope({
    super.key,
    required this.isTwoPane,
    required super.child,
  });

  final bool isTwoPane;

  static bool isTwoPaneOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<CourseDetailPaneScope>()
            ?.isTwoPane ??
        false;
  }

  @override
  bool updateShouldNotify(CourseDetailPaneScope oldWidget) =>
      isTwoPane != oldWidget.isTwoPane;
}

/// Adaptive shell wrapping `/courses/:cid` and all nested course tab routes
/// (spec §5.4, §5.5, §6.5).
///
/// - Compact / medium (`< 840`): single pane rendering [child] directly.
/// - Expanded (`>= 840`): two-pane layout with the course tab list on the left
///   and the active tab's route [child] on the right.
class CourseDetailShell extends ConsumerWidget {
  const CourseDetailShell({
    super.key,
    required this.courseId,
    required this.location,
    required this.child,
  });

  final int courseId;
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expanded =
        windowClassFor(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;

    if (!expanded) {
      return CourseDetailPaneScope(isTwoPane: false, child: child);
    }

    final l10n = AppLocalizations.of(context)!;
    final courseTitle = _resolveCourseTitle(ref, courseId, l10n);

    return CourseDetailPaneScope(
      isTwoPane: true,
      child: Row(
        children: [
          SizedBox(
            width: 280,
            child: Scaffold(
              appBar: AppBar(
                leading: BackButton(onPressed: () => context.go('/courses')),
                title: Text(
                  courseTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  RefreshButton(
                    onRefresh: () => ref
                        .read(courseDetailActionsProvider.notifier)
                        .refreshCourseAndTabs(courseId),
                  ),
                ],
              ),
              body: _CourseTabListBody(
                courseId: courseId,
                activeLocation: location,
                isTwoPane: true,
              ),
            ),
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Content rendered at `/courses/:cid`.
///
/// - On compact/medium screens: displays the course tab list page with the
///   course name in the app bar.
/// - On expanded screens: automatically navigates to the first visible native
///   tab (spec §6.5), or shows a launch card when the first visible tab is an
///   external tool or web tab.
class CourseDetailRootPane extends ConsumerStatefulWidget {
  const CourseDetailRootPane({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<CourseDetailRootPane> createState() =>
      _CourseDetailRootPaneState();
}

class _CourseDetailRootPaneState extends ConsumerState<CourseDetailRootPane> {
  int? _autoNavigatedCourseId;
  bool _launchingFirstTab = false;

  void _navigateBackFromCourse(BuildContext context) {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/courses');
    }
  }

  Future<void> _launchNonNativeTab(CourseTab tab, TabTarget target) async {
    if (_launchingFirstTab) return;
    setState(() => _launchingFirstTab = true);
    try {
      await _launchExternalOrWebTab(
        context,
        ref,
        courseId: widget.courseId,
        target: target,
      );
    } finally {
      if (mounted) {
        setState(() => _launchingFirstTab = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final l10n = AppLocalizations.of(context)!;

    if (!isTwoPane) {
      final courseTitle = _resolveCourseTitle(ref, widget.courseId, l10n);
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () => _navigateBackFromCourse(context),
          ),
          title: Text(
            courseTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            RefreshButton(
              onRefresh: () => ref
                  .read(courseDetailActionsProvider.notifier)
                  .refreshCourseAndTabs(widget.courseId),
            ),
          ],
        ),
        body: _CourseTabListBody(
          courseId: widget.courseId,
          activeLocation: null,
          isTwoPane: false,
        ),
      );
    }

    final tabsAsync = ref.watch(courseTabsProvider(widget.courseId));
    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));
    final tabsSnapshot = tabsAsync.hasValue ? tabsAsync.requireValue : null;

    return Scaffold(
      body: AsyncValueView<StreamSnapshot<List<CourseTab>>>(
        value: tabsAsync,
        isRefreshing: tabsSnapshot?.isRefreshing ?? false,
        cachedAt: tabsSnapshot?.updatedAt,
        onRetry: () => ref
            .read(courseDetailActionsProvider.notifier)
            .refreshCourseAndTabs(widget.courseId),
        data: (snapshot) {
          final visible = visibleTabs(snapshot.data);
          if (visible.isEmpty) {
            return EmptyState(
              icon: Icons.school_outlined,
              message: l10n.courseTabsEmpty,
            );
          }

          final firstTab = visible.first;
          final needsDefaultView = firstTab.id.trim().toLowerCase() == 'home';
          if (needsDefaultView &&
              !courseAsync.hasValue &&
              !courseAsync.hasError) {
            return const SkeletonListView();
          }

          final defaultView = courseAsync.asData?.value.data.defaultView;
          final target = targetForTab(
            firstTab,
            courseId: widget.courseId,
            defaultView: defaultView,
          );

          if (target is NativeTab) {
            if (_autoNavigatedCourseId != widget.courseId) {
              _autoNavigatedCourseId = widget.courseId;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  context.go(target.location);
                }
              });
            }
            return const SkeletonListView();
          }

          return _ExternalTabCardScaffold(
            title: firstTab.label,
            isTwoPane: true,
            isLaunching: _launchingFirstTab,
            onLaunch: () => unawaited(_launchNonNativeTab(firstTab, target)),
          );
        },
      ),
    );
  }
}

/// Fallback page for deep links to `/courses/:cid/tabs/:tabId` (spec §5.5).
class CourseTabLaunchPage extends ConsumerStatefulWidget {
  const CourseTabLaunchPage({
    super.key,
    required this.courseId,
    required this.tabId,
  });

  final int courseId;
  final String tabId;

  @override
  ConsumerState<CourseTabLaunchPage> createState() =>
      _CourseTabLaunchPageState();
}

class _CourseTabLaunchPageState extends ConsumerState<CourseTabLaunchPage> {
  bool _launching = false;

  Future<void> _launch(TabTarget target) async {
    if (_launching) return;
    setState(() => _launching = true);
    try {
      await _launchExternalOrWebTab(
        context,
        ref,
        courseId: widget.courseId,
        target: target,
      );
    } finally {
      if (mounted) {
        setState(() => _launching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final tabsAsync = ref.watch(courseTabsProvider(widget.courseId));
    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));

    final matchingTab = tabsAsync.asData?.value.data
        .where((t) => t.id == widget.tabId)
        .firstOrNull;
    final effectiveTab =
        matchingTab ??
        CourseTab(
          id: widget.tabId,
          label: l10n.routeCourseTab,
          type: widget.tabId.startsWith(externalToolTabPrefix)
              ? 'external'
              : 'internal',
        );
    final target = targetForTab(
      effectiveTab,
      courseId: widget.courseId,
      defaultView: courseAsync.asData?.value.data.defaultView,
    );

    if (target is NativeTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(target.location);
        }
      });
      return const Scaffold(body: SkeletonListView());
    }

    return _ExternalTabCardScaffold(
      title: effectiveTab.label.isNotEmpty
          ? effectiveTab.label
          : l10n.routeCourseTab,
      isTwoPane: isTwoPane,
      isLaunching: _launching,
      onLaunch: () => unawaited(_launch(target)),
    );
  }
}

class _ExternalTabCardScaffold extends StatelessWidget {
  const _ExternalTabCardScaffold({
    required this.title,
    required this.isTwoPane,
    required this.isLaunching,
    required this.onLaunch,
  });

  final String title;
  final bool isTwoPane;
  final bool isLaunching;
  final VoidCallback onLaunch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.open_in_browser, size: 48, color: colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                l10n.courseTabExternalHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: isLaunching ? null : onLaunch,
                icon: isLaunching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.open_in_new),
                label: Text(l10n.openInBrowser),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseTabListBody extends ConsumerStatefulWidget {
  const _CourseTabListBody({
    required this.courseId,
    required this.activeLocation,
    required this.isTwoPane,
  });

  final int courseId;
  final String? activeLocation;
  final bool isTwoPane;

  @override
  ConsumerState<_CourseTabListBody> createState() => _CourseTabListBodyState();
}

class _CourseTabListBodyState extends ConsumerState<_CourseTabListBody> {
  String? _launchingTabId;

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshCourseAndTabs(widget.courseId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _onTapTab(CourseTab tab, String? defaultView) async {
    if (_launchingTabId != null) return;

    final target = targetForTab(
      tab,
      courseId: widget.courseId,
      defaultView: defaultView,
    );

    switch (target) {
      case NativeTab(:final location):
        if (widget.isTwoPane) {
          context.go(location);
        } else {
          unawaited(context.push(location));
        }
        return;

      case ExternalToolTab():
      case WebTab():
        setState(() => _launchingTabId = tab.id);
        try {
          await _launchExternalOrWebTab(
            context,
            ref,
            courseId: widget.courseId,
            target: target,
          );
        } finally {
          if (mounted) {
            setState(() => _launchingTabId = null);
          }
        }
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tabsAsync = ref.watch(courseTabsProvider(widget.courseId));
    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final tabsSnapshot = tabsAsync.hasValue ? tabsAsync.requireValue : null;
    final defaultView = courseAsync.asData?.value.data.defaultView;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshCourseAndTabs(widget.courseId);
    }

    return AsyncValueView<StreamSnapshot<List<CourseTab>>>(
      value: tabsAsync,
      isRefreshing: tabsSnapshot?.isRefreshing ?? false,
      cachedAt: tabsSnapshot?.updatedAt,
      onRetry: handleRefresh,
      onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
      data: (snapshot) {
        final tabs = visibleTabs(snapshot.data);
        final activeTab = widget.activeLocation != null
            ? activeTabForLocation(
                tabs,
                widget.activeLocation!,
                courseId: widget.courseId,
                defaultView: defaultView,
              )
            : null;

        return PlatformRefresh(
          onRefresh: handleRefresh,
          child: tabs.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: EmptyState(
                        icon: Icons.school_outlined,
                        message: l10n.courseTabsEmpty,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: tabs.length,
                  separatorBuilder: (_, _) => widget.isTwoPane
                      ? const SizedBox.shrink()
                      : const Divider(height: 1, indent: 56),
                  itemBuilder: (context, index) {
                    final tab = tabs[index];
                    final target = targetForTab(
                      tab,
                      courseId: widget.courseId,
                      defaultView: defaultView,
                    );
                    final isSelected =
                        widget.isTwoPane && activeTab?.id == tab.id;
                    final isLaunching = _launchingTabId == tab.id;
                    final isExternal = target is! NativeTab;

                    return _CourseTabRow(
                      tab: tab,
                      target: target,
                      selected: isSelected,
                      isTwoPane: widget.isTwoPane,
                      isLaunching: isLaunching,
                      isExternal: isExternal,
                      onTap: () => unawaited(_onTapTab(tab, defaultView)),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _CourseTabRow extends StatelessWidget {
  const _CourseTabRow({
    required this.tab,
    required this.target,
    required this.selected,
    required this.isTwoPane,
    required this.isLaunching,
    required this.isExternal,
    required this.onTap,
  });

  final CourseTab tab;
  final TabTarget target;
  final bool selected;
  final bool isTwoPane;
  final bool isLaunching;
  final bool isExternal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = tab.label.trim().isNotEmpty ? tab.label.trim() : tab.id;

    Widget? trailing;
    if (isLaunching) {
      trailing = const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (isExternal) {
      trailing = Icon(
        Icons.open_in_new,
        size: 18,
        color: colorScheme.onSurfaceVariant,
      );
    } else if (!isTwoPane) {
      trailing = Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant);
    }

    return Padding(
      padding: isTwoPane
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
          : EdgeInsets.zero,
      child: ListTile(
        selected: selected,
        selectedTileColor: isTwoPane ? colorScheme.secondaryContainer : null,
        selectedColor: isTwoPane ? colorScheme.onSecondaryContainer : null,
        shape: isTwoPane
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
            : null,
        leading: Icon(_iconForTab(tab, target)),
        title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}

IconData _iconForTab(CourseTab tab, TabTarget target) {
  final lowerId = tab.id.trim().toLowerCase();
  return switch (lowerId) {
    'home' => Icons.home_outlined,
    'modules' => Icons.view_module_outlined,
    'assignments' => Icons.assignment_outlined,
    'discussions' => Icons.forum_outlined,
    'announcements' => Icons.campaign_outlined,
    'files' => Icons.folder_outlined,
    'pages' => Icons.article_outlined,
    'grades' => Icons.grade_outlined,
    'syllabus' => Icons.menu_book_outlined,
    _ => switch (target) {
      ExternalToolTab() => Icons.extension_outlined,
      WebTab() => Icons.public,
      NativeTab() => Icons.chevron_right,
    },
  };
}

String _resolveCourseTitle(WidgetRef ref, int courseId, AppLocalizations l10n) {
  final detailCourse = ref.watch(courseDetailProvider(courseId)).asData?.value;
  if (detailCourse != null && detailCourse.data.name.trim().isNotEmpty) {
    return detailCourse.data.name.trim();
  }
  final feedCourses = ref.watch(coursesFeedProvider).asData?.value.courses;
  if (feedCourses != null) {
    for (final course in feedCourses) {
      if (course.id == courseId && course.name.trim().isNotEmpty) {
        return course.name.trim();
      }
    }
  }
  return l10n.routeCourseDetail;
}

Future<void> _launchExternalOrWebTab(
  BuildContext context,
  WidgetRef ref, {
  required int courseId,
  required TabTarget target,
}) async {
  switch (target) {
    case ExternalToolTab(:final tabId):
      try {
        final launchUrl = await ref
            .read(canvasClientProvider)
            .externalTools
            .launchUrlForTab(courseId: courseId, tabId: tabId);
        if (!context.mounted) return;
        unawaited(context.push('/web', extra: launchUrl));
      } catch (error) {
        if (!context.mounted) return;
        _showTabLaunchError(context, error);
      }
      return;

    case WebTab(:final htmlUrl):
      await openLinkTarget(context, ref, CanvasWeb(htmlUrl));
      return;

    case NativeTab():
      return;
  }
}

void _showTabLaunchError(BuildContext context, Object error) {
  final l10n = AppLocalizations.of(context)!;
  final message = switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
      statusCode,
    ),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorOpenLink,
  };
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
