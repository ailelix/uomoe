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
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/discussions/reply_tree.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/unread_dot.dart';

/// Course Discussions list screen at `/courses/:cid/discussions` (spec §6.5).
///
/// Renders a paged list of course discussions (excluding announcements),
/// showing title, author, last reply time, unread badge, and pinned/locked
/// indicators, with pull-to-refresh, load-more pagination, and a "New
/// discussion" action.
class DiscussionListPage extends ConsumerStatefulWidget {
  const DiscussionListPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<DiscussionListPage> createState() => _DiscussionListPageState();
}

class _DiscussionListPageState extends ConsumerState<DiscussionListPage> {
  final List<DiscussionTopic> _extraTopics = [];
  PageCursor? _extraNextCursor;
  bool _hasLoadedExtra = false;
  bool _loadingMore = false;
  Object? _loadMoreError;
  int _paginationGeneration = 0;
  StreamSubscription<Paged<DiscussionTopic>>? _loadMoreSub;

  @override
  void didUpdateWidget(covariant DiscussionListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId) {
      _resetPagination();
    }
  }

  @override
  void dispose() {
    _loadMoreSub?.cancel();
    super.dispose();
  }

  void _resetPagination() {
    _loadMoreSub?.cancel();
    _loadMoreSub = null;
    _paginationGeneration++;
    _extraTopics.clear();
    _extraNextCursor = null;
    _hasLoadedExtra = false;
    _loadingMore = false;
    _loadMoreError = null;
  }

  Future<void> _handleRefresh() async {
    setState(_resetPagination);
    await ref
        .read(discussionsActionsProvider.notifier)
        .refreshTopics(widget.courseId);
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

  void _loadMore(PageCursor cursor) {
    if (_loadingMore) return;
    _loadMoreSub?.cancel();

    final generation = _paginationGeneration;
    final baseCount = _extraTopics.length;

    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    final stream = ref
        .read(canvasClientProvider)
        .discussions
        .watchNextTopics(cursor);

    _loadMoreSub = stream.listen(
      (page) {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _extraTopics
            ..length = baseCount
            ..addAll(page.items);
          _extraNextCursor = page.next;
          _hasLoadedExtra = true;
          _loadMoreError = null;
        });
      },
      onError: (Object error, StackTrace _) {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMore = false;
          _loadMoreError = error;
        });
      },
      onDone: () {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMore = false;
        });
      },
    );
  }

  Future<void> _openNewDiscussion() async {
    final created = await context.push<bool>(
      '/courses/${widget.courseId}/discussions/new',
    );
    if (!mounted || created != true) return;
    setState(_resetPagination);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);

    final firstPageAsync = ref.watch(
      courseDiscussionsFirstPageProvider(widget.courseId),
    );
    final locallyRead = ref.watch(locallyReadDiscussionsProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = firstPageAsync.hasValue
        ? firstPageAsync.requireValue
        : null;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeDiscussions),
        actions: [RefreshButton(onRefresh: _handleRefresh)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(_openNewDiscussion()),
        icon: const Icon(Icons.edit_outlined),
        label: Text(l10n.discussionNewAction),
      ),
      body: AsyncValueView<StreamSnapshot<Paged<DiscussionTopic>>>(
        value: firstPageAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: _handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final firstPage = feed.data;
          final topics = mergeDiscussionPages(firstPage.items, _extraTopics);
          final nextCursor = _hasLoadedExtra
              ? _extraNextCursor
              : firstPage.next;
          final now = DateTime.now();

          return PlatformRefresh(
            onRefresh: _handleRefresh,
            child: topics.isEmpty && nextCursor == null
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.forum_outlined,
                          message: l10n.discussionsEmpty,
                        ),
                      ),
                    ),
                  )
                : NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (nextCursor != null &&
                          !_loadingMore &&
                          _loadMoreError == null &&
                          notification.metrics.pixels >=
                              notification.metrics.maxScrollExtent - 200) {
                        _loadMore(nextCursor);
                      }
                      return false;
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: topics.length + (nextCursor != null ? 1 : 0),
                      separatorBuilder: (_, index) {
                        if (index >= topics.length - 1) {
                          return const SizedBox.shrink();
                        }
                        return const Divider(height: 1, indent: 40);
                      },
                      itemBuilder: (context, index) {
                        if (index >= topics.length) {
                          return _LoadMoreFooter(
                            loading: _loadingMore,
                            error: _loadMoreError,
                            onLoadMore: () => _loadMore(nextCursor!),
                          );
                        }

                        final topic = topics[index];
                        final isLocallyRead = locallyRead.contains((
                          courseId: widget.courseId,
                          topicId: topic.id,
                        ));
                        final unreadCount = isLocallyRead
                            ? 0
                            : topic.unreadCount;
                        final isUnread =
                            !isLocallyRead &&
                            (unreadCount > 0 ||
                                topic.readState?.trim().toLowerCase() ==
                                    'unread');

                        return _DiscussionTopicRow(
                          topic: topic,
                          unread: isUnread,
                          unreadCount: unreadCount,
                          now: now,
                          locale: locale,
                          theme: theme,
                          colorScheme: colorScheme,
                          l10n: l10n,
                          onTap: () {
                            if (isAnonymousDiscussion(topic)) {
                              unawaited(
                                openLinkTarget(
                                  context,
                                  ref,
                                  CanvasWeb(
                                    discussionWebUrl(
                                      courseId: widget.courseId,
                                      topicId: topic.id,
                                      htmlUrl: topic.htmlUrl,
                                    ),
                                  ),
                                ),
                              );
                              return;
                            }
                            unawaited(
                              context.push(
                                '/courses/${widget.courseId}/discussions/${topic.id}',
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _DiscussionTopicRow extends StatelessWidget {
  const _DiscussionTopicRow({
    required this.topic,
    required this.unread,
    required this.unreadCount,
    required this.now,
    required this.locale,
    required this.theme,
    required this.colorScheme,
    required this.l10n,
    required this.onTap,
  });

  final DiscussionTopic topic;
  final bool unread;
  final int unreadCount;
  final DateTime now;
  final String locale;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final author = topic.authorName?.trim();
    final timeLabel = _buildTimeLabel();
    final subtitleParts = <String>[
      if (author != null && author.isNotEmpty) author,
      ?timeLabel,
      if (topic.discussionSubentryCount > 0)
        l10n.discussionRepliesCount(topic.discussionSubentryCount),
    ];

    return UnreadListTile(
      unread: unread,
      title: Row(
        children: [
          if (topic.pinned) ...[
            Tooltip(
              message: l10n.discussionPinned,
              child: Icon(
                Icons.push_pin_outlined,
                size: 16,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              topic.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: unread
                  ? const TextStyle(fontWeight: FontWeight.w600)
                  : null,
            ),
          ),
          if (topic.locked) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: l10n.discussionLocked,
              child: Icon(
                Icons.lock_outline,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      subtitle: subtitleParts.isNotEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unreadCount > 0) ...[
            Semantics(
              label: l10n.discussionUnreadCount(unreadCount),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  unreadCount.toString(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
        ],
      ),
      onTap: onTap,
    );
  }

  String? _buildTimeLabel() {
    final lastReply = topic.lastReplyAt;
    if (lastReply != null) {
      return l10n.discussionLastReplyAt(
        _formatDiscussionDate(lastReply, now, locale),
      );
    }
    final postedAt = topic.postedAt;
    if (postedAt != null) {
      return _formatDiscussionDate(postedAt, now, locale);
    }
    return null;
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({
    required this.loading,
    required this.error,
    required this.onLoadMore,
  });

  final bool loading;
  final Object? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _localizedDiscussionError(l10n, error!),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onLoadMore,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: OutlinedButton(
          onPressed: onLoadMore,
          child: Text(l10n.discussionLoadMore),
        ),
      ),
    );
  }
}

String _formatDiscussionDate(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).add_Hm().format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}

String _localizedDiscussionError(AppLocalizations l10n, Object error) {
  return switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
      statusCode,
    ),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorUnknown,
  };
}
