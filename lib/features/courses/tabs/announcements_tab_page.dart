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
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/unread_dot.dart';

/// Reusable announcement list sorted newest first with bold unread titles
/// (shared between Course Announcements §6.5 and Messages Announcements §6.6).
class AnnouncementListView extends StatelessWidget {
  const AnnouncementListView({
    super.key,
    required this.announcements,
    required this.isUnread,
    required this.onRefresh,
    required this.onTap,
    this.courseNameBuilder,
    this.selectedAnnouncementId,
    this.emptyMessage,
  });

  final List<Announcement> announcements;
  final bool Function(Announcement announcement) isUnread;
  final Future<void> Function() onRefresh;
  final void Function(Announcement announcement) onTap;
  final String? Function(Announcement announcement)? courseNameBuilder;
  final int? selectedAnnouncementId;
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final sorted = sortAnnouncementsNewestFirst(announcements);
    final now = DateTime.now();

    return PlatformRefresh(
      onRefresh: onRefresh,
      child: sorted.isEmpty
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: EmptyState(
                    icon: Icons.campaign_outlined,
                    message: emptyMessage ?? l10n.announcementsEmpty,
                  ),
                ),
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: sorted.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 40),
              itemBuilder: (context, index) {
                final item = sorted[index];
                final unread = isUnread(item);
                final courseName = courseNameBuilder?.call(item)?.trim();
                final author = item.authorName?.trim();
                final subtitleParts = <String>[
                  if (courseName != null && courseName.isNotEmpty) courseName,
                  if (author != null && author.isNotEmpty) author,
                  if (item.postedAt != null)
                    _formatAnnouncementDate(item.postedAt!, now, locale),
                ];

                return UnreadListTile(
                  unread: unread,
                  selected: selectedAnnouncementId == item.id,
                  title: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: unread
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null,
                  ),
                  subtitle: subtitleParts.isNotEmpty
                      ? Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        )
                      : null,
                  trailing: Icon(
                    Icons.chevron_right,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => onTap(item),
                );
              },
            ),
    );
  }
}

/// Course Announcements tab showing all course announcements (not restricted
/// to 30 days, spec §6.5).
class AnnouncementsTabPage extends ConsumerWidget {
  const AnnouncementsTabPage({super.key, required this.courseId});

  final int courseId;

  Future<void> _handleSignInAgain(WidgetRef ref) async {
    try {
      await ref.read(canvasAuthProvider).login();
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshAnnouncements(courseId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final announcementsAsync = ref.watch(courseAnnouncementsProvider(courseId));
    final locallyRead = ref.watch(locallyReadAnnouncementsProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = announcementsAsync.hasValue
        ? announcementsAsync.requireValue
        : null;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshAnnouncements(courseId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeAnnouncements),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<List<Announcement>>>(
        value: announcementsAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner
            ? null
            : () => unawaited(_handleSignInAgain(ref)),
        data: (feed) => AnnouncementListView(
          announcements: feed.data,
          isUnread: (a) =>
              isAnnouncementUnread(a) &&
              !locallyRead.contains((courseId: courseId, topicId: a.id)),
          onRefresh: handleRefresh,
          onTap: (announcement) {
            unawaited(
              context.push(
                '/courses/$courseId/announcements/${announcement.id}',
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Announcement detail screen at `/courses/:cid/announcements/:tid`
/// (spec §6.5, §6.6, §6.10).
///
/// Renders title, author/date metadata, and [CanvasHtml] body, and marks the
/// announcement as read via `DiscussionsApi.markTopicRead` on open.
class AnnouncementDetailPage extends ConsumerStatefulWidget {
  const AnnouncementDetailPage({
    super.key,
    required this.courseId,
    required this.topicId,
    this.automaticallyImplyLeading = true,
  });

  final int courseId;
  final int topicId;
  final bool automaticallyImplyLeading;

  @override
  ConsumerState<AnnouncementDetailPage> createState() =>
      _AnnouncementDetailPageState();
}

class _AnnouncementDetailPageState
    extends ConsumerState<AnnouncementDetailPage> {
  CourseTopicKey? _markedReadKey;
  bool _openingInBrowser = false;

  CourseTopicKey get _key =>
      (courseId: widget.courseId, topicId: widget.topicId);

  @override
  void initState() {
    super.initState();
    _scheduleMarkRead();
  }

  @override
  void didUpdateWidget(covariant AnnouncementDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId ||
        oldWidget.topicId != widget.topicId) {
      _scheduleMarkRead();
    }
  }

  void _scheduleMarkRead() {
    final key = _key;
    if (_markedReadKey == key) return;
    _markedReadKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(courseDetailActionsProvider.notifier)
            .markAnnouncementRead(key.courseId, key.topicId),
      );
    });
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshAnnouncementDetail(widget.courseId, widget.topicId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _openInBrowser(DiscussionTopic? topic) async {
    if (_openingInBrowser) return;
    setState(() => _openingInBrowser = true);
    try {
      final url =
          topic?.htmlUrl ??
          Uri.https(
            defaultCanvasHost,
            '/courses/${widget.courseId}/discussion_topics/${widget.topicId}',
          );
      await openLinkTarget(context, ref, CanvasWeb(url));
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
    final topicAsync = ref.watch(courseAnnouncementDetailProvider(_key));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = topicAsync.hasValue ? topicAsync.requireValue : null;
    final loadedTopic = snapshot?.data;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshAnnouncementDetail(widget.courseId, widget.topicId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.automaticallyImplyLeading,
        title: Text(l10n.routeAnnouncementDetail),
        actions: [
          RefreshButton(onRefresh: handleRefresh),
          IconButton(
            tooltip: l10n.openInBrowser,
            onPressed: _openingInBrowser
                ? null
                : () => unawaited(_openInBrowser(loadedTopic)),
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
      body: AsyncValueView<StreamSnapshot<DiscussionTopic>>(
        value: topicAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final topic = feed.data;
          final author = topic.authorName?.trim();
          final postedAt = topic.postedAt;
          final metaParts = <String>[
            if (author != null && author.isNotEmpty) author,
            if (postedAt != null)
              DateFormat.yMMMd(locale).add_Hm().format(postedAt.toLocal()),
          ];
          final body = topic.messageHtml?.trim();

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(topic.title, style: theme.textTheme.headlineSmall),
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      metaParts.join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  if (body == null || body.isEmpty)
                    EmptyState(
                      icon: Icons.campaign_outlined,
                      message: l10n.announcementEmptyBody,
                    )
                  else
                    CanvasHtml(
                      html: topic.messageHtml!,
                      courseId: widget.courseId,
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

String _formatAnnouncementDate(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).add_Hm().format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}
