import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/tabs/announcements_tab_page.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/messages/messages_logic.dart';
import 'package:uomoe/features/messages/messages_providers.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/segmented_toggle.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/unread_dot.dart';
import 'package:uomoe/shared/window_size.dart';

/// Exposes whether the enclosing [MessagesShell] is currently rendering its
/// expanded two-pane layout so detail screens can suppress redundant back
/// buttons.
class MessagesPaneScope extends InheritedWidget {
  const MessagesPaneScope({
    super.key,
    required this.isTwoPane,
    required super.child,
  });

  final bool isTwoPane;

  static bool isTwoPaneOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MessagesPaneScope>()
            ?.isTwoPane ??
        false;
  }

  @override
  bool updateShouldNotify(MessagesPaneScope oldWidget) =>
      isTwoPane != oldWidget.isTwoPane;
}

/// Adaptive shell wrapping `/messages`, `/messages/conversations/:id`, and
/// `/messages/compose` (spec §5.4, §5.5, §6.6).
///
/// - Compact / medium (`< 840`): single pane rendering [child] directly.
/// - Expanded (`>= 840`): two-pane layout with [MessagesListPane] on the left
///   and the selected conversation, announcement, or compose view on the right.
class MessagesShell extends StatelessWidget {
  const MessagesShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final expanded =
        windowClassFor(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;

    if (!expanded) {
      return MessagesPaneScope(isTwoPane: false, child: child);
    }

    return MessagesPaneScope(
      isTwoPane: true,
      child: Row(
        children: [
          SizedBox(
            width: 360,
            child: MessagesListPane(activeLocation: location, isTwoPane: true),
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Content rendered at `/messages`.
///
/// - On compact/medium screens: renders the full [MessagesListPane].
/// - On expanded screens: renders the selected announcement detail when one is
///   chosen from the list, or an empty selection prompt.
class MessagesRootPane extends ConsumerWidget {
  const MessagesRootPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTwoPane = MessagesPaneScope.isTwoPaneOf(context);
    if (!isTwoPane) {
      return const MessagesListPane(activeLocation: null, isTwoPane: false);
    }

    final selectedAnnouncement = ref.watch(selectedMessageAnnouncementProvider);
    if (selectedAnnouncement != null) {
      return AnnouncementDetailPage(
        courseId: selectedAnnouncement.courseId,
        topicId: selectedAnnouncement.topicId,
        automaticallyImplyLeading: false,
      );
    }

    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: EmptyState(
        icon: Icons.forum_outlined,
        message: l10n.messagesSelectPrompt,
      ),
    );
  }
}

/// Messages list supporting both default Segments mode (Inbox | Announcements)
/// and Timeline mode (via `appSettings.messagesTimeline`) per spec §6.6.
class MessagesListPane extends ConsumerStatefulWidget {
  const MessagesListPane({
    super.key,
    required this.activeLocation,
    required this.isTwoPane,
  });

  final String? activeLocation;
  final bool isTwoPane;

  @override
  ConsumerState<MessagesListPane> createState() => _MessagesListPaneState();
}

class _MessagesListPaneState extends ConsumerState<MessagesListPane> {
  // Pagination state for Inbox segment (reset on filter change or refresh).
  ConversationScope _inboxPagedScope = ConversationScope.inbox;
  final List<Conversation> _inboxExtra = [];
  PageCursor? _inboxNextCursor;
  bool _inboxHasExtra = false;
  bool _inboxLoadingMore = false;
  Object? _inboxLoadMoreError;
  int _inboxGen = 0;
  StreamSubscription<Paged<Conversation>>? _inboxMoreSub;

  // Pagination state for Timeline mode (always ConversationScope.inbox).
  final List<Conversation> _timelineExtra = [];
  PageCursor? _timelineNextCursor;
  bool _timelineHasExtra = false;
  bool _timelineLoadingMore = false;
  Object? _timelineLoadMoreError;
  int _timelineGen = 0;
  StreamSubscription<Paged<Conversation>>? _timelineMoreSub;

  @override
  void dispose() {
    _inboxMoreSub?.cancel();
    _timelineMoreSub?.cancel();
    super.dispose();
  }

  void _resetInboxPagination(ConversationScope scope) {
    _inboxMoreSub?.cancel();
    _inboxMoreSub = null;
    _inboxGen++;
    _inboxPagedScope = scope;
    _inboxExtra.clear();
    _inboxNextCursor = null;
    _inboxHasExtra = false;
    _inboxLoadingMore = false;
    _inboxLoadMoreError = null;
  }

  void _resetTimelinePagination() {
    _timelineMoreSub?.cancel();
    _timelineMoreSub = null;
    _timelineGen++;
    _timelineExtra.clear();
    _timelineNextCursor = null;
    _timelineHasExtra = false;
    _timelineLoadingMore = false;
    _timelineLoadMoreError = null;
  }

  Future<void> _handleRefreshInbox(ConversationScope scope) async {
    setState(() => _resetInboxPagination(scope));
    await ref
        .read(messagesActionsProvider.notifier)
        .refreshConversations(scope);
  }

  Future<void> _handleRefreshAnnouncements() async {
    await ref.read(messagesActionsProvider.notifier).refreshAnnouncements();
  }

  Future<void> _handleRefreshTimeline() async {
    setState(_resetTimelinePagination);
    await ref.read(messagesActionsProvider.notifier).refreshTimeline();
  }

  Future<void> _handleSignInAgain(Future<void> Function() afterSignIn) async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await afterSignIn();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  void _loadMoreInbox(PageCursor cursor) {
    if (_inboxLoadingMore) return;
    _inboxMoreSub?.cancel();

    final generation = _inboxGen;
    final baseCount = _inboxExtra.length;

    setState(() {
      _inboxLoadingMore = true;
      _inboxLoadMoreError = null;
    });

    final stream = ref
        .read(canvasClientProvider)
        .inbox
        .watchNextConversations(cursor);

    _inboxMoreSub = stream.listen(
      (page) {
        if (!mounted || generation != _inboxGen) return;
        setState(() {
          _inboxExtra
            ..length = baseCount
            ..addAll(page.items);
          _inboxNextCursor = page.next;
          _inboxHasExtra = true;
          _inboxLoadMoreError = null;
        });
      },
      onError: (Object error, StackTrace _) {
        if (!mounted || generation != _inboxGen) return;
        setState(() {
          _inboxLoadingMore = false;
          _inboxLoadMoreError = error;
        });
      },
      onDone: () {
        if (!mounted || generation != _inboxGen) return;
        setState(() {
          _inboxLoadingMore = false;
        });
      },
    );
  }

  void _loadMoreTimeline(PageCursor cursor) {
    if (_timelineLoadingMore) return;
    _timelineMoreSub?.cancel();

    final generation = _timelineGen;
    final baseCount = _timelineExtra.length;

    setState(() {
      _timelineLoadingMore = true;
      _timelineLoadMoreError = null;
    });

    final stream = ref
        .read(canvasClientProvider)
        .inbox
        .watchNextConversations(cursor);

    _timelineMoreSub = stream.listen(
      (page) {
        if (!mounted || generation != _timelineGen) return;
        setState(() {
          _timelineExtra
            ..length = baseCount
            ..addAll(page.items);
          _timelineNextCursor = page.next;
          _timelineHasExtra = true;
          _timelineLoadMoreError = null;
        });
      },
      onError: (Object error, StackTrace _) {
        if (!mounted || generation != _timelineGen) return;
        setState(() {
          _timelineLoadingMore = false;
          _timelineLoadMoreError = error;
        });
      },
      onDone: () {
        if (!mounted || generation != _timelineGen) return;
        setState(() {
          _timelineLoadingMore = false;
        });
      },
    );
  }

  void _openCompose() {
    ref.read(selectedMessageAnnouncementProvider.notifier).clear();
    if (widget.isTwoPane) {
      context.go('/messages/compose');
    } else {
      unawaited(context.push('/messages/compose'));
    }
  }

  void _openConversation(Conversation conversation) {
    ref.read(selectedMessageAnnouncementProvider.notifier).clear();
    final location = '/messages/conversations/${conversation.id}';
    if (widget.isTwoPane) {
      context.go(location);
    } else {
      unawaited(context.push(location));
    }
  }

  void _openAnnouncement(Announcement announcement) {
    final courseId = courseIdForAnnouncement(announcement);
    if (courseId != null) {
      if (widget.isTwoPane) {
        ref.read(selectedMessageAnnouncementProvider.notifier).select((
          courseId: courseId,
          topicId: announcement.id,
        ));
        if (widget.activeLocation != '/messages') {
          context.go('/messages');
        }
      } else {
        unawaited(
          context.push('/courses/$courseId/announcements/${announcement.id}'),
        );
      }
      return;
    }

    final url = announcement.htmlUrl;
    if (url != null) {
      unawaited(openLinkTarget(context, ref, CanvasWeb(url)));
    }
  }

  Map<int, String> _courseNamesMap() {
    final courses = ref.watch(coursesFeedProvider).asData?.value.courses;
    if (courses == null || courses.isEmpty) return const {};
    return {
      for (final course in courses)
        course.id: course.name.trim().isNotEmpty
            ? course.name.trim()
            : (course.courseCode?.trim() ?? ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final timelineMode = ref.watch(
      appSettingsProvider.select((s) => s.messagesTimeline),
    );
    final selectedSegment = ref.watch(messagesSegmentProvider);
    final showFab = timelineMode || selectedSegment == MessagesSegment.inbox;
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    Future<void> handleRefresh() {
      if (timelineMode) return _handleRefreshTimeline();
      if (selectedSegment == MessagesSegment.announcements) {
        return _handleRefreshAnnouncements();
      }
      return _handleRefreshInbox(_inboxPagedScope);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navMessages),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              onPressed: _openCompose,
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.messagesNewAction),
            )
          : null,
      body: timelineMode
          ? _buildTimelineBody(
              context,
              l10n,
              shellShowsLoginBanner: shellShowsLoginBanner,
            )
          : _buildSegmentsBody(
              context,
              l10n,
              selectedSegment: selectedSegment,
              shellShowsLoginBanner: shellShowsLoginBanner,
            ),
    );
  }

  Widget _buildSegmentsBody(
    BuildContext context,
    AppLocalizations l10n, {
    required MessagesSegment selectedSegment,
    required bool shellShowsLoginBanner,
  }) {
    final inboxUnread = ref.watch(inboxUnreadCountProvider).asData?.value ?? 0;
    final announcementsUnread = ref.watch(
      recentAnnouncementsUnreadCountProvider,
    );

    final inboxLabel = inboxUnread > 0
        ? l10n.messagesSegmentInboxCount(inboxUnread)
        : l10n.messagesSegmentInbox;
    final announcementsLabel = announcementsUnread > 0
        ? l10n.messagesSegmentAnnouncementsCount(announcementsUnread)
        : l10n.messagesSegmentAnnouncements;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SegmentedToggle<MessagesSegment>(
            options: [
              SegmentedToggleOption<MessagesSegment>(
                value: MessagesSegment.inbox,
                label: inboxLabel,
              ),
              SegmentedToggleOption<MessagesSegment>(
                value: MessagesSegment.announcements,
                label: announcementsLabel,
              ),
            ],
            selected: selectedSegment,
            onChanged: (next) {
              ref.read(messagesSegmentProvider.notifier).select(next);
            },
          ),
        ),
        Expanded(
          child: switch (selectedSegment) {
            MessagesSegment.inbox => _buildInboxSegment(
              context,
              l10n,
              shellShowsLoginBanner: shellShowsLoginBanner,
            ),
            MessagesSegment.announcements => _buildAnnouncementsSegment(
              context,
              l10n,
              shellShowsLoginBanner: shellShowsLoginBanner,
            ),
          },
        ),
      ],
    );
  }

  Widget _buildInboxSegment(
    BuildContext context,
    AppLocalizations l10n, {
    required bool shellShowsLoginBanner,
  }) {
    final filter = ref.watch(inboxFilterProvider);
    final scope = scopeForInboxFilter(filter);
    if (_inboxPagedScope != scope) {
      _resetInboxPagination(scope);
    }

    final firstPageAsync = ref.watch(conversationsFirstPageProvider(scope));
    final locallyRead = ref.watch(locallyReadConversationsProvider);
    final currentUserId = ref.watch(canvasAuthProvider).userId;
    final selectedConversationId =
        widget.isTwoPane && widget.activeLocation != null
        ? parseConversationIdFromLocation(widget.activeLocation!)
        : null;

    final snapshot = firstPageAsync.hasValue
        ? firstPageAsync.requireValue
        : null;

    final emptyMessage = switch (filter) {
      InboxFilter.inbox => l10n.messagesInboxEmpty,
      InboxFilter.unread => l10n.messagesUnreadEmpty,
      InboxFilter.sent => l10n.messagesSentEmpty,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: DropdownButtonFormField<InboxFilter>(
                initialValue: filter,
                isDense: true,
                decoration: InputDecoration(
                  labelText: l10n.messagesFilterLabel,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: [
                  DropdownMenuItem(
                    value: InboxFilter.inbox,
                    child: Text(l10n.messagesFilterInbox),
                  ),
                  DropdownMenuItem(
                    value: InboxFilter.unread,
                    child: Text(l10n.messagesFilterUnread),
                  ),
                  DropdownMenuItem(
                    value: InboxFilter.sent,
                    child: Text(l10n.messagesFilterSent),
                  ),
                ],
                onChanged: (next) {
                  if (next == null || next == filter) return;
                  setState(
                    () => _resetInboxPagination(scopeForInboxFilter(next)),
                  );
                  ref.read(inboxFilterProvider.notifier).select(next);
                },
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: AsyncValueView<StreamSnapshot<Paged<Conversation>>>(
            value: firstPageAsync,
            isRefreshing: snapshot?.isRefreshing ?? false,
            cachedAt: snapshot?.updatedAt,
            onRetry: () => _handleRefreshInbox(scope),
            onSignIn: shellShowsLoginBanner
                ? null
                : () => unawaited(
                    _handleSignInAgain(() => _handleRefreshInbox(scope)),
                  ),
            data: (feed) {
              final conversations = mergeConversationPages(
                feed.data.items,
                _inboxExtra,
              );
              final nextCursor = _inboxHasExtra
                  ? _inboxNextCursor
                  : feed.data.next;
              final now = DateTime.now();
              final locale = Localizations.localeOf(context).toLanguageTag();

              return PlatformRefresh(
                onRefresh: () => _handleRefreshInbox(scope),
                child: conversations.isEmpty && nextCursor == null
                    ? LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: EmptyState(
                                  icon: Icons.mail_outline,
                                  message: emptyMessage,
                                ),
                              ),
                            ),
                      )
                    : NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (nextCursor != null &&
                              !_inboxLoadingMore &&
                              _inboxLoadMoreError == null &&
                              notification.metrics.pixels >=
                                  notification.metrics.maxScrollExtent - 200) {
                            _loadMoreInbox(nextCursor);
                          }
                          return false;
                        },
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 88),
                          itemCount:
                              conversations.length +
                              (nextCursor != null ? 1 : 0),
                          separatorBuilder: (_, index) {
                            if (index >= conversations.length - 1) {
                              return const SizedBox.shrink();
                            }
                            return const Divider(height: 1, indent: 40);
                          },
                          itemBuilder: (context, index) {
                            if (index >= conversations.length) {
                              return _MessagesLoadMoreFooter(
                                loading: _inboxLoadingMore,
                                error: _inboxLoadMoreError,
                                onLoadMore: () => _loadMoreInbox(nextCursor!),
                              );
                            }
                            final conv = conversations[index];
                            final unread =
                                conv.isUnread && !locallyRead.contains(conv.id);
                            return _ConversationListTile(
                              conversation: conv,
                              unread: unread,
                              selected:
                                  widget.isTwoPane &&
                                  selectedConversationId == conv.id,
                              currentUserId: currentUserId,
                              now: now,
                              locale: locale,
                              showLeadingIcon: false,
                              showChevron: !widget.isTwoPane,
                              onTap: () => _openConversation(conv),
                            );
                          },
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementsSegment(
    BuildContext context,
    AppLocalizations l10n, {
    required bool shellShowsLoginBanner,
  }) {
    final announcementsAsync = ref.watch(recentAnnouncementsProvider);
    final locallyRead = ref.watch(locallyReadAnnouncementsProvider);
    final locallyReadIds = {for (final k in locallyRead) k.topicId};
    final courseNames = _courseNamesMap();
    final selectedAnnouncement = ref.watch(selectedMessageAnnouncementProvider);
    final highlightAnnouncementId =
        widget.isTwoPane && widget.activeLocation == '/messages'
        ? selectedAnnouncement?.topicId
        : null;

    final snapshot = announcementsAsync.hasValue
        ? announcementsAsync.requireValue
        : null;

    return AsyncValueView<StreamSnapshot<List<Announcement>>>(
      value: announcementsAsync,
      isRefreshing: snapshot?.isRefreshing ?? false,
      cachedAt: snapshot?.updatedAt,
      onRetry: _handleRefreshAnnouncements,
      onSignIn: shellShowsLoginBanner
          ? null
          : () => unawaited(_handleSignInAgain(_handleRefreshAnnouncements)),
      data: (feed) => AnnouncementListView(
        announcements: feed.data,
        isUnread: (a) =>
            isAnnouncementUnread(a) && !locallyReadIds.contains(a.id),
        courseNameBuilder: (a) {
          final cid = courseIdForAnnouncement(a);
          return cid == null ? null : courseNames[cid];
        },
        selectedAnnouncementId: highlightAnnouncementId,
        emptyMessage: l10n.messagesAnnouncementsEmpty,
        onRefresh: _handleRefreshAnnouncements,
        onTap: _openAnnouncement,
      ),
    );
  }

  Widget _buildTimelineBody(
    BuildContext context,
    AppLocalizations l10n, {
    required bool shellShowsLoginBanner,
  }) {
    final convAsync = ref.watch(
      conversationsFirstPageProvider(ConversationScope.inbox),
    );
    final annAsync = ref.watch(recentAnnouncementsProvider);

    final hasConvData = convAsync.hasValue;
    final hasAnnData = annAsync.hasValue;

    if (!hasConvData && !hasAnnData) {
      if (convAsync.hasError || annAsync.hasError) {
        final error = convAsync.hasError ? convAsync.error! : annAsync.error!;
        if (error is NeedsLoginException && !shellShowsLoginBanner) {
          return Column(
            children: [
              NeedsLoginBanner(
                onSignIn: () =>
                    unawaited(_handleSignInAgain(_handleRefreshTimeline)),
              ),
              Expanded(
                child: ErrorState(
                  error: error,
                  onRetry: () => unawaited(_handleRefreshTimeline()),
                ),
              ),
            ],
          );
        }
        return ErrorState(
          error: error,
          onRetry: () => unawaited(_handleRefreshTimeline()),
        );
      }
      return const SkeletonListView();
    }

    final convSnap = hasConvData ? convAsync.requireValue : null;
    final annSnap = hasAnnData ? annAsync.requireValue : null;

    final isRefreshing =
        (convSnap?.isRefreshing ?? false) ||
        (annSnap?.isRefreshing ?? false) ||
        convAsync.isLoading ||
        annAsync.isLoading;

    final error = convAsync.hasError
        ? convAsync.error
        : annAsync.hasError
        ? annAsync.error
        : null;
    final cachedAt = convSnap?.updatedAt ?? annSnap?.updatedAt;

    final conversations = mergeConversationPages(
      convSnap?.data.items ?? const [],
      _timelineExtra,
    );
    final nextCursor = _timelineHasExtra
        ? _timelineNextCursor
        : convSnap?.data.next;
    final announcements = annSnap?.data ?? const <Announcement>[];
    final entries = mergeTimeline(conversations, announcements);

    final locallyReadConvs = ref.watch(locallyReadConversationsProvider);
    final locallyReadAnns = ref.watch(locallyReadAnnouncementsProvider);
    final locallyReadAnnIds = {for (final k in locallyReadAnns) k.topicId};
    final currentUserId = ref.watch(canvasAuthProvider).userId;
    final courseNames = _courseNamesMap();
    final selectedConversationId =
        widget.isTwoPane && widget.activeLocation != null
        ? parseConversationIdFromLocation(widget.activeLocation!)
        : null;
    final selectedAnnouncement = ref.watch(selectedMessageAnnouncementProvider);
    final highlightAnnouncementId =
        widget.isTwoPane && widget.activeLocation == '/messages'
        ? selectedAnnouncement?.topicId
        : null;

    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toLanguageTag();

    return Column(
      children: [
        if (isRefreshing) const LinearProgressIndicator(minHeight: 2),
        if (error is NeedsLoginException && !shellShowsLoginBanner)
          NeedsLoginBanner(
            onSignIn: () =>
                unawaited(_handleSignInAgain(_handleRefreshTimeline)),
          ),
        if (error is OfflineException) OfflineChip(updatedAt: cachedAt),
        Expanded(
          child: PlatformRefresh(
            onRefresh: _handleRefreshTimeline,
            child: entries.isEmpty && nextCursor == null
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.forum_outlined,
                          message: l10n.messagesTimelineEmpty,
                        ),
                      ),
                    ),
                  )
                : NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (nextCursor != null &&
                          !_timelineLoadingMore &&
                          _timelineLoadMoreError == null &&
                          notification.metrics.pixels >=
                              notification.metrics.maxScrollExtent - 200) {
                        _loadMoreTimeline(nextCursor);
                      }
                      return false;
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: entries.length + (nextCursor != null ? 1 : 0),
                      separatorBuilder: (_, index) {
                        if (index >= entries.length - 1) {
                          return const SizedBox.shrink();
                        }
                        return const Divider(height: 1, indent: 56);
                      },
                      itemBuilder: (context, index) {
                        if (index >= entries.length) {
                          return _MessagesLoadMoreFooter(
                            loading: _timelineLoadingMore,
                            error: _timelineLoadMoreError,
                            onLoadMore: () => _loadMoreTimeline(nextCursor!),
                          );
                        }
                        final entry = entries[index];
                        return switch (entry) {
                          ConversationEntry(:final conversation) =>
                            _ConversationListTile(
                              conversation: conversation,
                              unread:
                                  conversation.isUnread &&
                                  !locallyReadConvs.contains(conversation.id),
                              selected:
                                  widget.isTwoPane &&
                                  selectedConversationId == conversation.id,
                              currentUserId: currentUserId,
                              now: now,
                              locale: locale,
                              showLeadingIcon: true,
                              showChevron: !widget.isTwoPane,
                              onTap: () => _openConversation(conversation),
                            ),
                          AnnouncementEntry(:final announcement) =>
                            _TimelineAnnouncementTile(
                              announcement: announcement,
                              courseName:
                                  courseNames[courseIdForAnnouncement(
                                    announcement,
                                  )],
                              unread:
                                  isAnnouncementUnread(announcement) &&
                                  !locallyReadAnnIds.contains(announcement.id),
                              selected:
                                  widget.isTwoPane &&
                                  highlightAnnouncementId == announcement.id,
                              now: now,
                              locale: locale,
                              showChevron: !widget.isTwoPane,
                              onTap: () => _openAnnouncement(announcement),
                            ),
                        };
                      },
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _ConversationListTile extends StatelessWidget {
  const _ConversationListTile({
    required this.conversation,
    required this.unread,
    required this.selected,
    required this.currentUserId,
    required this.now,
    required this.locale,
    required this.showLeadingIcon,
    required this.showChevron,
    required this.onTap,
  });

  final Conversation conversation;
  final bool unread;
  final bool selected;
  final int? currentUserId;
  final DateTime now;
  final String locale;
  final bool showLeadingIcon;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final participants = conversationParticipantsLabel(
      conversation,
      currentUserId: currentUserId,
    );
    final senderText = participants.isNotEmpty
        ? participants
        : l10n.messagesUnknownAuthor;
    final subject = conversation.subject.trim().isNotEmpty
        ? conversation.subject.trim()
        : l10n.messagesNoSubject;
    final snippet = conversation.lastMessage?.trim();
    final timeText = conversation.lastMessageAt != null
        ? formatMessageListTime(conversation.lastMessageAt!, now, locale)
        : null;

    return UnreadListTile(
      unread: unread,
      selected: selected,
      leading: showLeadingIcon
          ? Icon(
              Icons.mail,
              color: unread
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            )
          : null,
      title: Row(
        children: [
          Expanded(
            child: Text(
              senderText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: unread
                  ? theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    )
                  : theme.textTheme.bodyLarge,
            ),
          ),
          if (timeText != null) ...[
            const SizedBox(width: 8),
            Text(
              timeText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: unread
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                fontWeight: unread ? FontWeight.w600 : null,
              ),
            ),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            subject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: unread ? FontWeight.w600 : null,
              color: colorScheme.onSurface,
            ),
          ),
          if (snippet != null && snippet.isNotEmpty)
            Text(
              snippet,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      trailing: showChevron
          ? Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant)
          : null,
      onTap: onTap,
    );
  }
}

class _TimelineAnnouncementTile extends StatelessWidget {
  const _TimelineAnnouncementTile({
    required this.announcement,
    required this.courseName,
    required this.unread,
    required this.selected,
    required this.now,
    required this.locale,
    required this.showChevron,
    required this.onTap,
  });

  final Announcement announcement;
  final String? courseName;
  final bool unread;
  final bool selected;
  final DateTime now;
  final String locale;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final timeText = announcement.postedAt != null
        ? formatMessageListTime(announcement.postedAt!, now, locale)
        : null;
    final trimmedCourse = courseName?.trim();
    final trimmedAuthor = announcement.authorName?.trim();
    final metaParts = <String>[
      if (trimmedCourse != null && trimmedCourse.isNotEmpty) trimmedCourse,
      if (trimmedAuthor != null && trimmedAuthor.isNotEmpty) trimmedAuthor,
    ];

    return UnreadListTile(
      unread: unread,
      selected: selected,
      leading: Icon(
        Icons.campaign,
        color: unread ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              announcement.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: unread
                  ? const TextStyle(fontWeight: FontWeight.w600)
                  : null,
            ),
          ),
          if (timeText != null) ...[
            const SizedBox(width: 8),
            Text(
              timeText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: unread
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                fontWeight: unread ? FontWeight.w600 : null,
              ),
            ),
          ],
        ],
      ),
      subtitle: metaParts.isNotEmpty
          ? Text(
              metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: showChevron
          ? Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant)
          : null,
      onTap: onTap,
    );
  }
}

class _MessagesLoadMoreFooter extends StatelessWidget {
  const _MessagesLoadMoreFooter({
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
              localizedMessageError(l10n, error!),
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
          child: Text(l10n.messagesLoadMore),
        ),
      ),
    );
  }
}

/// Formats a Canvas UTC timestamp concisely for message list rows.
String formatMessageListTime(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return DateFormat.Hm(locale).format(local);
  }
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}

/// Maps `core` exceptions to localized user-facing error copy.
String localizedMessageError(AppLocalizations l10n, Object error) {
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
