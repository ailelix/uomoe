import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Pages list tab with the course front page pinned at the top
/// (spec §6.5).
class PagesPage extends ConsumerWidget {
  const PagesPage({super.key, required this.courseId});

  final int courseId;

  Future<void> _handleSignInAgain(WidgetRef ref) async {
    try {
      await ref.read(canvasAuthProvider).login();
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshPages(courseId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final pagesAsync = ref.watch(coursePagesProvider(courseId));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = pagesAsync.hasValue ? pagesAsync.requireValue : null;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshPages(courseId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routePages),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<List<CanvasPageSummary>>>(
        value: pagesAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner
            ? null
            : () => unawaited(_handleSignInAgain(ref)),
        data: (feed) {
          final pages = sortPagesWithFrontPageFirst(feed.data);
          final now = DateTime.now();

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: pages.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.article_outlined,
                          message: l10n.pagesEmpty,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: pages.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 56),
                    itemBuilder: (context, index) {
                      final page = pages[index];
                      final updatedLabel = page.updatedAt != null
                          ? l10n.pageUpdatedAt(
                              _formatDate(page.updatedAt!, now, locale),
                            )
                          : null;

                      return ListTile(
                        leading: Icon(
                          page.frontPage
                              ? Icons.home_outlined
                              : Icons.article_outlined,
                          color: page.frontPage
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                page.title.trim().isNotEmpty
                                    ? page.title.trim()
                                    : page.url,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (page.frontPage) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  l10n.pagesFrontPageBadge,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: updatedLabel != null
                            ? Text(
                                updatedLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: Icon(
                          Icons.chevron_right,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        onTap: () {
                          final slug = Uri.encodeComponent(page.url);
                          unawaited(
                            context.push('/courses/$courseId/pages/$slug'),
                          );
                        },
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

String _formatDate(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}
