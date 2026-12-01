import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';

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

final _courseDiscussionsForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);
final _discussionTopicForceNetworkProvider = Provider<Set<CourseTopicKey>>(
  (ref) => <CourseTopicKey>{},
);
final _discussionThreadForceNetworkProvider = Provider<Set<CourseTopicKey>>(
  (ref) => <CourseTopicKey>{},
);

/// Watches the first page of discussion topics for [courseId] (spec §6.5).
final courseDiscussionsFirstPageProvider =
    StreamProvider.family<StreamSnapshot<Paged<DiscussionTopic>>, int>((
      ref,
      courseId,
    ) {
      final discussions = ref.watch(canvasClientProvider).discussions;
      final forceNetwork = ref
          .read(_courseDiscussionsForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        discussions.watchTopics(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches a single discussion topic (or announcement topic) by
/// `(courseId, topicId)` (spec §6.5.3).
final discussionTopicProvider =
    StreamProvider.family<StreamSnapshot<DiscussionTopic>, CourseTopicKey>((
      ref,
      key,
    ) {
      final discussions = ref.watch(canvasClientProvider).discussions;
      final forceNetwork = ref
          .read(_discussionTopicForceNetworkProvider)
          .remove(key);
      return _wrapRefreshStream(
        discussions.watchTopic(
          key.courseId,
          key.topicId,
          forceNetwork: forceNetwork,
        ),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches the reply thread and participant map for a discussion topic
/// (spec §6.5.3).
final discussionThreadProvider =
    StreamProvider.family<StreamSnapshot<DiscussionThread>, CourseTopicKey>((
      ref,
      key,
    ) {
      final discussions = ref.watch(canvasClientProvider).discussions;
      final forceNetwork = ref
          .read(_discussionThreadForceNetworkProvider)
          .remove(key);
      return _wrapRefreshStream(
        discussions.watchThread(
          key.courseId,
          key.topicId,
          forceNetwork: forceNetwork,
        ),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Tracks discussions marked read during this session so list unread indicators
/// clear immediately while background refreshes settle.
class LocallyReadDiscussionsNotifier extends Notifier<Set<CourseTopicKey>> {
  @override
  Set<CourseTopicKey> build() => const <CourseTopicKey>{};

  void markRead(CourseTopicKey key) {
    if (state.contains(key)) return;
    state = {...state, key};
  }
}

final locallyReadDiscussionsProvider =
    NotifierProvider<LocallyReadDiscussionsNotifier, Set<CourseTopicKey>>(
      LocallyReadDiscussionsNotifier.new,
    );

/// Coordinates forced network refreshes, mark-read calls, topic creation, and
/// replies for course discussions (spec §5.3, §6.5.3).
class DiscussionsActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> refreshTopics(int courseId) async {
    ref.read(_courseDiscussionsForceNetworkProvider).add(courseId);
    ref.invalidate(courseDiscussionsFirstPageProvider(courseId));
    try {
      await ref.read(courseDiscussionsFirstPageProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshDetail(int courseId, int topicId) async {
    final key = (courseId: courseId, topicId: topicId);
    ref.read(_discussionTopicForceNetworkProvider).add(key);
    ref.read(_discussionThreadForceNetworkProvider).add(key);
    ref.invalidate(discussionTopicProvider(key));
    ref.invalidate(discussionThreadProvider(key));

    await Future.wait([
      ref.read(discussionTopicProvider(key).future).catchError((_) {
        return StreamSnapshot<DiscussionTopic>(
          data: DiscussionTopic(id: topicId, title: ''),
          isRefreshing: false,
        );
      }),
      ref.read(discussionThreadProvider(key).future).catchError((_) {
        return const StreamSnapshot<DiscussionThread>(
          data: DiscussionThread(entries: [], participants: {}),
          isRefreshing: false,
        );
      }),
    ]);
  }

  Future<void> refreshThread(int courseId, int topicId) async {
    final key = (courseId: courseId, topicId: topicId);
    ref.read(_discussionThreadForceNetworkProvider).add(key);
    ref.invalidate(discussionThreadProvider(key));
    try {
      await ref.read(discussionThreadProvider(key).future);
    } catch (_) {
      // Failure is surfaced through the thread error view.
    }
  }

  /// Marks a discussion topic (or announcement routed via discussion detail)
  /// as read. Non-fatal when offline or on transient network errors.
  Future<void> markTopicRead(int courseId, int topicId) async {
    final key = (courseId: courseId, topicId: topicId);
    try {
      await ref
          .read(canvasClientProvider)
          .discussions
          .markTopicRead(courseId, topicId);
      ref.read(locallyReadDiscussionsProvider.notifier).markRead(key);
      ref.read(locallyReadAnnouncementsProvider.notifier).markRead(key);
      ref.read(_courseDiscussionsForceNetworkProvider).add(courseId);
      ref.invalidate(courseDiscussionsFirstPageProvider(courseId));
      ref
          .read(courseDetailActionsProvider.notifier)
          .invalidateCourseUnread(courseId);
    } catch (_) {
      // Non-fatal: discussion remains readable offline/on transient errors.
    }
  }

  /// Creates a new discussion topic and forces a refresh of the topic list.
  Future<DiscussionTopic> createTopic({
    required int courseId,
    required String title,
    required String messageHtml,
  }) async {
    final created = await ref
        .read(canvasClientProvider)
        .discussions
        .createTopic(courseId, title: title, messageHtml: messageHtml);
    ref.read(_courseDiscussionsForceNetworkProvider).add(courseId);
    ref.invalidate(courseDiscussionsFirstPageProvider(courseId));
    return created;
  }

  /// Posts a reply to a discussion topic (or nested reply when [parentEntryId]
  /// is provided) and refreshes the thread, topic metadata, and topic list.
  Future<DiscussionEntry> reply({
    required int courseId,
    required int topicId,
    required String messageHtml,
    int? parentEntryId,
  }) async {
    final created = await ref
        .read(canvasClientProvider)
        .discussions
        .reply(
          courseId,
          topicId,
          messageHtml,
          parentEntryId: parentEntryId,
        );
    final key = (courseId: courseId, topicId: topicId);
    ref.read(_discussionThreadForceNetworkProvider).add(key);
    ref.read(_discussionTopicForceNetworkProvider).add(key);
    ref.read(_courseDiscussionsForceNetworkProvider).add(courseId);
    ref.invalidate(discussionThreadProvider(key));
    ref.invalidate(discussionTopicProvider(key));
    ref.invalidate(courseDiscussionsFirstPageProvider(courseId));
    try {
      await ref.read(discussionThreadProvider(key).future);
    } catch (_) {
      // Reply succeeded on Canvas; thread refresh errors surface in the view.
    }
    return created;
  }
}

/// Provider for discussion refresh, mark-read, creation, and reply actions.
final discussionsActionsProvider =
    NotifierProvider<DiscussionsActionsNotifier, void>(
      DiscussionsActionsNotifier.new,
    );
