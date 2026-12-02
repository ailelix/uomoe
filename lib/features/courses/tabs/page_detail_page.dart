import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Page detail screen rendering HTML via [CanvasHtml] (spec §6.5, §6.10).
///
/// The reserved [pageUrl] `'front_page'` loads the course's front page via
/// `ContentApi.watchFrontPage`.
class PageDetailPage extends ConsumerStatefulWidget {
  const PageDetailPage({
    super.key,
    required this.courseId,
    required this.pageUrl,
    this.moduleItemId,
  });

  final int courseId;
  final String pageUrl;
  final int? moduleItemId;

  @override
  ConsumerState<PageDetailPage> createState() => _PageDetailPageState();
}

class _PageDetailPageState extends ConsumerState<PageDetailPage> {
  bool _openingInBrowser = false;

  CoursePageKey get _key => (courseId: widget.courseId, pageUrl: widget.pageUrl);

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshPageDetail(widget.courseId, widget.pageUrl);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Uri _webUrlForPage(CanvasPage? page) {
    final slug = page?.url.trim();
    if (slug != null && slug.isNotEmpty) {
      return Uri.https(
        defaultCanvasHost,
        '/courses/${widget.courseId}/pages/${Uri.encodeComponent(slug)}',
      );
    }
    if (widget.pageUrl.isNotEmpty && widget.pageUrl != 'front_page') {
      return Uri.https(
        defaultCanvasHost,
        '/courses/${widget.courseId}/pages/${Uri.encodeComponent(widget.pageUrl)}',
      );
    }
    return Uri.https(defaultCanvasHost, '/courses/${widget.courseId}');
  }

  Future<void> _openInBrowser(CanvasPage? page) async {
    if (_openingInBrowser) return;
    setState(() => _openingInBrowser = true);
    try {
      await openLinkTarget(context, ref, CanvasWeb(_webUrlForPage(page)));
    } finally {
      if (mounted) {
        setState(() => _openingInBrowser = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final pageAsync = ref.watch(coursePageDetailProvider(_key));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = pageAsync.hasValue ? pageAsync.requireValue : null;
    final loadedPage = snapshot?.data;
    final appBarTitle = loadedPage != null && loadedPage.title.trim().isNotEmpty
        ? loadedPage.title.trim()
        : l10n.routePageDetail;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshPageDetail(widget.courseId, widget.pageUrl);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading:
            !(isTwoPane && widget.pageUrl == 'front_page'),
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
                : () => unawaited(_openInBrowser(loadedPage)),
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
      body: AsyncValueView<StreamSnapshot<CanvasPage?>>(
        value: pageAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final page = feed.data;
          final body = page?.body?.trim();

          return RefreshIndicator(
            onRefresh: handleRefresh,
            child: page == null
                ? _ScrollableEmpty(
                    icon: Icons.article_outlined,
                    message: l10n.pageFrontPageEmpty,
                  )
                : (body == null || body.isEmpty)
                    ? _ScrollableEmpty(
                        icon: Icons.article_outlined,
                        message: l10n.pageEmptyBody,
                      )
                    : SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (page.updatedAt != null) ...[
                              Text(
                                l10n.pageUpdatedAt(
                                  DateFormat.yMMMd(locale)
                                      .add_Hm()
                                      .format(page.updatedAt!.toLocal()),
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            CanvasHtml(
                              html: page.body!,
                              courseId: widget.courseId,
                            ),
                            const SizedBox(height: 16),
                            ModuleSequenceBar(
                              courseId: widget.courseId,
                              moduleItemId: widget.moduleItemId,
                              asset: ModuleAsset(
                                type: 'page',
                                pageUrl: widget.pageUrl,
                              ),
                            ),
                          ],
                        ),
                      ),
          );
        },
      ),
    );
  }
}

class _ScrollableEmpty extends StatelessWidget {
  const _ScrollableEmpty({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: EmptyState(icon: icon, message: message),
        ),
      ),
    );
  }
}
