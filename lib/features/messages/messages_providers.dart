import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_ordering.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/messages/messages_logic.dart';

Stream<StreamSnapshot<T>> _wrapRefreshStream<T>(
  Stream<T> source, {
  required bool forceNetwork,
  required void Function(void Function()) onDispose,
}) {
  final controller = StreamController<StreamSnapshot<T>>();
  var hasValue = false;
  late T lastValue;
  DateTime? lastUpdatedAt;

  final subscription = source.listen(
    (value) {
      hasValue = true;
      lastValue = value;
      lastUpdatedAt = DateTime.now();
      if (!controller.isClosed) {
        controller.add(
          StreamSnapshot<T>(
            data: value,
            isRefreshing: !forceNetwork,
            updatedAt: lastUpdatedAt,
          ),
        );
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!controller.isClosed) {
        controller.addError(error, stackTrace);
      }
    },
    onDone: () {
      if (!controller.isClosed) {
        if (hasValue && !forceNetwork) {
          controller.add(
            StreamSnapshot<T>(
              data: lastValue,
              isRefreshing: false,
              updatedAt: lastUpdatedAt,
            ),
          );
        }
        controller.close();
      }
    },
  );

  onDispose(() {
    subscription.cancel();
    controller.close();
  });

  return controller.stream;
}

/// Active segment in Messages segments mode (default: Inbox, spec §6.6).
class MessagesSegmentNotifier extends Notifier<MessagesSegment> {
  @override
  MessagesSegment build() => MessagesSegment.inbox;

  void select(MessagesSegment segment) {
    if (state == segment) return;
    state = segment;
  }
}

final messagesSegmentProvider =
    NotifierProvider<MessagesSegmentNotifier, MessagesSegment>(
      MessagesSegmentNotifier.new,
    );

/// Active Inbox scope filter (Inbox / Unread / Sent, spec §6.6).
class InboxFilterNotifier extends Notifier<InboxFilter> {
  @override
  InboxFilter build() => InboxFilter.inbox;

  void select(InboxFilter filter) {
    if (state == filter) return;
    state = filter;
  }
}

final inboxFilterProvider = NotifierProvider<InboxFilterNotifier, InboxFilter>(
  InboxFilterNotifier.new,
);

/// Selected announcement shown in the right pane of Messages expanded two-pane
/// layout (cleared whenever a conversation or compose route is selected).
class SelectedMessageAnnouncementNotifier extends Notifier<CourseTopicKey?> {
  @override
  CourseTopicKey? build() => null;

  void select(CourseTopicKey? key) {
    if (state == key) return;
    state = key;
  }

  void clear() {
    if (state == null) return;
    state = null;
  }
}

final selectedMessageAnnouncementProvider =
    NotifierProvider<SelectedMessageAnnouncementNotifier, CourseTopicKey?>(
      SelectedMessageAnnouncementNotifier.new,
    );

/// Tracks conversations marked read during this session so list rows update
/// immediately while background refreshes settle.
class LocallyReadConversationsNotifier extends Notifier<Set<int>> {
  @override
  Set<int> build() => const <int>{};

  void markRead(int conversationId) {
    if (state.contains(conversationId)) return;
    state = {...state, conversationId};
  }
}

final locallyReadConversationsProvider =
    NotifierProvider<LocallyReadConversationsNotifier, Set<int>>(
      LocallyReadConversationsNotifier.new,
    );

final _conversationsForceNetworkProvider = Provider<Set<ConversationScope>>(
  (ref) => <ConversationScope>{},
);
final _conversationDetailForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);

class _RecentAnnouncementsFetchOptions {
  bool forceNetwork = false;
}

final _recentAnnouncementsFetchOptionsProvider =
    Provider<_RecentAnnouncementsFetchOptions>(
      (ref) => _RecentAnnouncementsFetchOptions(),
    );

/// Watches the first page of Canvas Inbox conversations for [scope] (spec §6.6).
final conversationsFirstPageProvider =
    StreamProvider.family<StreamSnapshot<Paged<Conversation>>, ConversationScope>(
      (ref, scope) {
        final inbox = ref.watch(canvasClientProvider).inbox;
        final forceNetwork = ref
            .read(_conversationsForceNetworkProvider)
            .remove(scope);
        return _wrapRefreshStream(
          inbox.watchConversations(scope: scope, forceNetwork: forceNetwork),
          forceNetwork: forceNetwork,
          onDispose: ref.onDispose,
        );
      },
    );

/// Watches the full thread of a single Inbox conversation by ID (spec §6.6).
final conversationDetailProvider =
    StreamProvider.family<StreamSnapshot<ConversationDetail>, int>((
      ref,
      conversationId,
    ) {
      final inbox = ref.watch(canvasClientProvider).inbox;
      final forceNetwork = ref
          .read(_conversationDetailForceNetworkProvider)
          .remove(conversationId);
      return _wrapRefreshStream(
        inbox.watchConversation(conversationId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Visible courses ordered using the same rules as the Courses tab (spec §6.4).
final messagesVisibleCoursesProvider = Provider<AsyncValue<List<Course>>>((ref) {
  final feedAsync = ref.watch(coursesFeedProvider);
  final overrides = ref.watch(
    appSettingsProvider.select((s) => s.courseOverrides),
  );
  return feedAsync.whenData(
    (feed) => orderedVisibleCourses(
      all: feed.courses,
      favoriteIds: feed.favoriteIds,
      overrides: overrides,
    ),
  );
});

@immutable
class _VisibleCourseIdsState {
  const _VisibleCourseIdsState.loading()
    : key = null,
      error = null,
      stackTrace = null;

  const _VisibleCourseIdsState.data(this.key)
    : error = null,
      stackTrace = null;

  const _VisibleCourseIdsState.error(this.error, this.stackTrace) : key = null;

  final String? key;
  final Object? error;
  final StackTrace? stackTrace;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _VisibleCourseIdsState &&
          key == other.key &&
          error == other.error;

  @override
  int get hashCode => Object.hash(key, error);
}

final _visibleCourseIdsProvider = Provider<_VisibleCourseIdsState>((ref) {
  final feedAsync = ref.watch(coursesFeedProvider);
  if (feedAsync.hasValue) {
    final feed = feedAsync.requireValue;
    final overrides = ref.watch(
      appSettingsProvider.select((s) => s.courseOverrides),
    );
    final visible = orderedVisibleCourses(
      all: feed.courses,
      favoriteIds: feed.favoriteIds,
      overrides: overrides,
    );
    final ids = [for (final c in visible) c.id]..sort();
    return _VisibleCourseIdsState.data(ids.join(','));
  }
  if (feedAsync.hasError) {
    return _VisibleCourseIdsState.error(
      feedAsync.error!,
      feedAsync.stackTrace ?? StackTrace.current,
    );
  }
  return const _VisibleCourseIdsState.loading();
});

/// Watches announcements from the last 30 days across all visible courses
/// (spec §6.6).
final recentAnnouncementsProvider =
    StreamProvider<StreamSnapshot<List<Announcement>>>((ref) {
      final idsState = ref.watch(_visibleCourseIdsProvider);
      if (idsState.error != null) {
        return Stream<StreamSnapshot<List<Announcement>>>.error(
          idsState.error!,
          idsState.stackTrace ?? StackTrace.current,
        );
      }
      final key = idsState.key;
      if (key == null) {
        // Courses are still loading: keep this provider loading until visible
        // course IDs are available.
        final pending = StreamController<StreamSnapshot<List<Announcement>>>();
        ref.onDispose(pending.close);
        return pending.stream;
      }
      if (key.isEmpty) {
        return Stream.value(
          const StreamSnapshot<List<Announcement>>(
            data: <Announcement>[],
            isRefreshing: false,
          ),
        );
      }

      final courseIds = [
        for (final part in key.split(',')) ?int.tryParse(part),
      ];
      final dashboard = ref.watch(canvasClientProvider).dashboard;
      final options = ref.read(_recentAnnouncementsFetchOptionsProvider);
      final forceNetwork = options.forceNetwork;
      options.forceNetwork = false;

      return _wrapRefreshStream(
        dashboard.watchAllAnnouncements(
          courseIds,
          forceNetwork: forceNetwork,
        ),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Fetches the Canvas inbox unread count from `DashboardApi.inboxUnreadCount`.
///
/// Failures (offline, expired session, uninitialized core in tests) safely
/// resolve to `0`.
final inboxUnreadCountProvider = FutureProvider<int>((ref) async {
  final session = ref.watch(canvasSessionProvider).asData?.value;
  if (session == SessionState.signedOut) return 0;
  try {
    return await ref.watch(canvasClientProvider).dashboard.inboxUnreadCount();
  } catch (_) {
    return 0;
  }
});

/// Unread count for recent (last-30-days) announcements across visible courses.
final recentAnnouncementsUnreadCountProvider = Provider<int>((ref) {
  final announcements =
      ref.watch(recentAnnouncementsProvider).asData?.value.data ?? const [];
  final locallyRead = ref.watch(locallyReadAnnouncementsProvider);
  final locallyReadIds = {for (final key in locallyRead) key.topicId};
  return unreadAnnouncementsCount(
    announcements,
    locallyReadIds: locallyReadIds,
  );
});

/// Total unread badge count shown on the Messages navigation tab (spec §6.2):
/// unread inbox conversations + unread recent announcements. Failures → `0`.
final messagesBadgeCountProvider = Provider<int>((ref) {
  final inboxUnread = ref.watch(inboxUnreadCountProvider).asData?.value ?? 0;
  final announcements =
      ref.watch(recentAnnouncementsProvider).asData?.value.data ?? const [];
  final locallyRead = ref.watch(locallyReadAnnouncementsProvider);
  final locallyReadIds = {for (final key in locallyRead) key.topicId};
  return messagesBadge(
    inboxUnread: inboxUnread,
    recentAnnouncements: announcements,
    locallyReadAnnouncementIds: locallyReadIds,
  );
});

/// Coordinates forced network refreshes, mark-read updates, replies, and new
/// message creation for the Messages feature (spec §5.3, §6.6).
class MessagesActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> refreshConversations(ConversationScope scope) async {
    ref.read(_conversationsForceNetworkProvider).add(scope);
    ref.invalidate(conversationsFirstPageProvider(scope));
    ref.invalidate(inboxUnreadCountProvider);
    try {
      await ref.read(conversationsFirstPageProvider(scope).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshAnnouncements() async {
    if (!ref.read(coursesFeedProvider).hasValue) {
      await ref.read(coursesActionsProvider.notifier).refresh();
    }
    ref.read(_recentAnnouncementsFetchOptionsProvider).forceNetwork = true;
    ref.invalidate(recentAnnouncementsProvider);
    try {
      await ref.read(recentAnnouncementsProvider.future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshTimeline() async {
    await Future.wait([
      refreshConversations(ConversationScope.inbox),
      refreshAnnouncements(),
    ]);
  }

  Future<void> refreshConversation(int conversationId) async {
    ref.read(_conversationDetailForceNetworkProvider).add(conversationId);
    ref.invalidate(conversationDetailProvider(conversationId));
    try {
      await ref.read(conversationDetailProvider(conversationId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  /// Marks a conversation as read on Canvas. Non-fatal when offline or on
  /// transient network errors so cached conversations remain readable.
  Future<void> markConversationRead(int conversationId) async {
    try {
      await ref
          .read(canvasClientProvider)
          .inbox
          .markConversationRead(conversationId);
      ref
          .read(locallyReadConversationsProvider.notifier)
          .markRead(conversationId);
      ref.invalidate(inboxUnreadCountProvider);

      final forceSet = ref.read(_conversationsForceNetworkProvider);
      forceSet.add(ConversationScope.inbox);
      forceSet.add(ConversationScope.unread);
      ref.invalidate(conversationsFirstPageProvider(ConversationScope.inbox));
      ref.invalidate(conversationsFirstPageProvider(ConversationScope.unread));
    } catch (_) {
      // Non-fatal: conversation stays readable offline.
    }
  }

  /// Replies to an existing conversation with optional attachments and
  /// refreshes the thread and inbox lists.
  Future<ConversationDetail> replyConversation({
    required int conversationId,
    required String body,
    List<UploadSource> attachments = const [],
  }) async {
    final updated = await ref
        .read(canvasClientProvider)
        .inbox
        .replyConversation(
          conversationId,
          body,
          attachments: attachments,
        );
    ref.read(_conversationDetailForceNetworkProvider).add(conversationId);
    ref.invalidate(conversationDetailProvider(conversationId));

    final forceSet = ref.read(_conversationsForceNetworkProvider);
    forceSet.addAll(const [
      ConversationScope.inbox,
      ConversationScope.unread,
      ConversationScope.sent,
    ]);
    ref.invalidate(conversationsFirstPageProvider(ConversationScope.inbox));
    ref.invalidate(conversationsFirstPageProvider(ConversationScope.unread));
    ref.invalidate(conversationsFirstPageProvider(ConversationScope.sent));
    ref.invalidate(inboxUnreadCountProvider);

    try {
      await ref.read(conversationDetailProvider(conversationId).future);
    } catch (_) {
      // Reply succeeded; any refresh failure surfaces in the conversation view.
    }
    return updated;
  }

  /// Creates a new conversation and refreshes inbox and sent lists.
  Future<ConversationDetail> createConversation({
    required List<String> recipientIds,
    required String subject,
    required String body,
    required int courseId,
    List<UploadSource> attachments = const [],
  }) async {
    final created = await ref
        .read(canvasClientProvider)
        .inbox
        .createConversation(
          recipientIds: recipientIds,
          subject: subject,
          body: body,
          courseId: courseId,
          attachments: attachments,
        );

    final forceSet = ref.read(_conversationsForceNetworkProvider);
    forceSet.addAll(const [
      ConversationScope.inbox,
      ConversationScope.sent,
    ]);
    ref.invalidate(conversationsFirstPageProvider(ConversationScope.inbox));
    ref.invalidate(conversationsFirstPageProvider(ConversationScope.sent));
    ref.invalidate(inboxUnreadCountProvider);

    return created;
  }
}

final messagesActionsProvider = NotifierProvider<MessagesActionsNotifier, void>(
  MessagesActionsNotifier.new,
);
