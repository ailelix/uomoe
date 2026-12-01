import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Combined snapshot of active courses and Canvas favourite course IDs,
/// preserving refresh status and cache timestamp for [AsyncValueView]
/// (spec §5.3, §6.4, §6.9).
@immutable
class CoursesFeedSnapshot {
  const CoursesFeedSnapshot({
    required this.courses,
    required this.favoriteIds,
    required this.isRefreshing,
    this.updatedAt,
  });

  final List<Course> courses;
  final Set<int> favoriteIds;
  final bool isRefreshing;
  final DateTime? updatedAt;
}

class _CoursesFetchOptions {
  bool forceNetwork = false;
}

final _coursesFetchOptionsProvider = Provider<_CoursesFetchOptions>(
  (ref) => _CoursesFetchOptions(),
);

final _courseUnreadForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);

/// Watches the active courses list and Canvas favourites together (spec §6.4).
///
/// Emits cached data immediately with `isRefreshing: true` while network
/// refreshes are still in flight, then settles to `isRefreshing: false` once
/// both underlying streams finish. If `watchFavoriteCourseIds` fails while
/// courses are available, favourites fall back to an empty set so the course
/// list remains usable.
final coursesFeedProvider = StreamProvider<CoursesFeedSnapshot>((ref) {
  final coursesApi = ref.watch(canvasClientProvider).courses;
  final options = ref.read(_coursesFetchOptionsProvider);
  final forceNetwork = options.forceNetwork;
  options.forceNetwork = false;

  final coursesStream = coursesApi.watchCourses(forceNetwork: forceNetwork);
  final favoritesStream = coursesApi.watchFavoriteCourseIds(
    forceNetwork: forceNetwork,
  );

  final controller = StreamController<CoursesFeedSnapshot>();
  List<Course>? lastCourses;
  Set<int>? lastFavorites;
  DateTime? lastUpdatedAt;
  var coursesDone = false;
  var favoritesDone = false;
  var lastEmittedRefreshing = false;
  var hasEmitted = false;

  void emitIfReady() {
    if (controller.isClosed) return;
    final courses = lastCourses;
    if (courses == null) return;
    if (lastFavorites == null && !favoritesDone) return;

    final refreshing = !forceNetwork && (!coursesDone || !favoritesDone);
    lastEmittedRefreshing = refreshing;
    hasEmitted = true;
    controller.add(
      CoursesFeedSnapshot(
        courses: courses,
        favoriteIds: lastFavorites ?? const <int>{},
        isRefreshing: refreshing,
        updatedAt: lastUpdatedAt,
      ),
    );
  }

  void closeIfBothDone() {
    if (!coursesDone || !favoritesDone || controller.isClosed) return;
    if (lastCourses != null && (!hasEmitted || lastEmittedRefreshing)) {
      emitIfReady();
    }
    controller.close();
  }

  final coursesSub = coursesStream.listen(
    (courses) {
      lastCourses = courses;
      lastUpdatedAt = DateTime.now();
      emitIfReady();
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!controller.isClosed) {
        controller.addError(error, stackTrace);
      }
      coursesDone = true;
      closeIfBothDone();
    },
    onDone: () {
      coursesDone = true;
      closeIfBothDone();
    },
  );

  final favoritesSub = favoritesStream.listen(
    (favorites) {
      lastFavorites = favorites;
      emitIfReady();
    },
    onError: (Object _, StackTrace _) {
      // Fall back to empty favourites if courses succeed; course errors are
      // surfaced through coursesSub.
      favoritesDone = true;
      emitIfReady();
      closeIfBothDone();
    },
    onDone: () {
      favoritesDone = true;
      closeIfBothDone();
    },
  );

  ref.onDispose(() {
    coursesSub.cancel();
    favoritesSub.cancel();
    controller.close();
  });

  return controller.stream;
});

/// Lazily watches unread announcement and discussion counts for a single
/// visible course (spec §6.4).
final courseUnreadProvider = StreamProvider.family<CourseUnread, int>((
  ref,
  courseId,
) {
  final dashboard = ref.watch(canvasClientProvider).dashboard;
  final forceNetwork = ref
      .read(_courseUnreadForceNetworkProvider)
      .remove(courseId);
  return dashboard.watchCourseUnread(courseId, forceNetwork: forceNetwork);
});

/// Coordinates forced network refreshes for courses, favourites, and unread
/// indicators (spec §5.3, §6.4).
class CoursesActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  /// Pull-to-refresh / Retry: forces a fresh network fetch of courses,
  /// favourites, and any currently visible course unread counts.
  Future<void> refresh({Iterable<int> visibleCourseIds = const []}) async {
    ref.read(_coursesFetchOptionsProvider).forceNetwork = true;
    ref.invalidate(coursesFeedProvider);

    final unreadForceSet = ref.read(_courseUnreadForceNetworkProvider);
    for (final courseId in visibleCourseIds) {
      unreadForceSet.add(courseId);
      ref.invalidate(courseUnreadProvider(courseId));
    }

    try {
      await ref.read(coursesFeedProvider.future);
    } catch (_) {
      // Failure is surfaced through coursesFeedProvider / AsyncValueView.
    }
  }
}

/// Provider for course list refresh actions.
final coursesActionsProvider = NotifierProvider<CoursesActionsNotifier, void>(
  CoursesActionsNotifier.new,
);

/// Snapshot emitted by cache-then-network Canvas stream providers, tracking
/// background refresh status and last update timestamp for [AsyncValueView]
/// (spec §5.3, §6.9).
@immutable
class StreamSnapshot<T> {
  const StreamSnapshot({
    required this.data,
    required this.isRefreshing,
    this.updatedAt,
  });

  final T data;
  final bool isRefreshing;
  final DateTime? updatedAt;
}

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

final _courseDetailForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});
final _courseTabsForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});
final _courseModulesForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});
final _coursePagesForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});
final _coursePageDetailForceNetworkProvider =
    Provider<Set<({int courseId, String pageUrl})>>(
      (ref) => <({int courseId, String pageUrl})>{},
    );
final _courseSyllabusForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);
final _courseAnnouncementsForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);
final _courseAnnouncementDetailForceNetworkProvider =
    Provider<Set<({int courseId, int topicId})>>(
      (ref) => <({int courseId, int topicId})>{},
    );

/// Watches detailed metadata (including `defaultView` and `syllabusBody`) for
/// a single course.
final courseDetailProvider = StreamProvider.family<StreamSnapshot<Course>, int>(
  (ref, courseId) {
    final courses = ref.watch(canvasClientProvider).courses;
    final forceNetwork = ref
        .read(_courseDetailForceNetworkProvider)
        .remove(courseId);
    return _wrapRefreshStream(
      courses.watchCourse(courseId, forceNetwork: forceNetwork),
      forceNetwork: forceNetwork,
      onDispose: ref.onDispose,
    );
  },
);

/// Watches the Course Tab list for [courseId] (spec §6.5).
final courseTabsProvider =
    StreamProvider.family<StreamSnapshot<List<CourseTab>>, int>((
      ref,
      courseId,
    ) {
      final courses = ref.watch(canvasClientProvider).courses;
      final forceNetwork = ref
          .read(_courseTabsForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        courses.watchTabs(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches modules and items for [courseId] (spec §6.5.1).
final courseModulesProvider =
    StreamProvider.family<StreamSnapshot<List<CanvasModule>>, int>((
      ref,
      courseId,
    ) {
      final content = ref.watch(canvasClientProvider).content;
      final forceNetwork = ref
          .read(_courseModulesForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        content.watchModules(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches the page list for [courseId] (spec §6.5).
final coursePagesProvider =
    StreamProvider.family<StreamSnapshot<List<CanvasPageSummary>>, int>((
      ref,
      courseId,
    ) {
      final content = ref.watch(canvasClientProvider).content;
      final forceNetwork = ref
          .read(_coursePagesForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        content.watchPages(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Key identifying a course page detail route.
typedef CoursePageKey = ({int courseId, String pageUrl});

/// Watches a single course page. The reserved `pageUrl` `'front_page'` loads
/// the course's front page via `ContentApi.watchFrontPage` (spec §6.5).
final coursePageDetailProvider =
    StreamProvider.family<StreamSnapshot<CanvasPage?>, CoursePageKey>((
      ref,
      key,
    ) {
      final content = ref.watch(canvasClientProvider).content;
      final forceNetwork = ref
          .read(_coursePageDetailForceNetworkProvider)
          .remove(key);
      final stream = key.pageUrl == 'front_page'
          ? content.watchFrontPage(key.courseId, forceNetwork: forceNetwork)
          : content.watchPage(
              key.courseId,
              key.pageUrl,
              forceNetwork: forceNetwork,
            );
      return _wrapRefreshStream<CanvasPage?>(
        stream,
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches the syllabus HTML body for [courseId] (spec §6.5).
final courseSyllabusProvider =
    StreamProvider.family<StreamSnapshot<String?>, int>((ref, courseId) {
      final content = ref.watch(canvasClientProvider).content;
      final forceNetwork = ref
          .read(_courseSyllabusForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream<String?>(
        content.watchSyllabus(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches all announcements for [courseId] (spec §6.5).
final courseAnnouncementsProvider =
    StreamProvider.family<StreamSnapshot<List<Announcement>>, int>((
      ref,
      courseId,
    ) {
      final content = ref.watch(canvasClientProvider).content;
      final forceNetwork = ref
          .read(_courseAnnouncementsForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        content.watchCourseAnnouncements(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Key identifying a course announcement detail route.
typedef CourseTopicKey = ({int courseId, int topicId});

/// Watches a single course announcement via `DiscussionsApi.watchTopic`.
final courseAnnouncementDetailProvider =
    StreamProvider.family<StreamSnapshot<DiscussionTopic>, CourseTopicKey>((
      ref,
      key,
    ) {
      final discussions = ref.watch(canvasClientProvider).discussions;
      final forceNetwork = ref
          .read(_courseAnnouncementDetailForceNetworkProvider)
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

/// Tracks announcements marked read during this session so the list reflects
/// read state immediately while the background refresh catches up.
class LocallyReadAnnouncementsNotifier extends Notifier<Set<CourseTopicKey>> {
  @override
  Set<CourseTopicKey> build() => const <CourseTopicKey>{};

  void markRead(CourseTopicKey key) {
    if (state.contains(key)) return;
    state = {...state, key};
  }
}

final locallyReadAnnouncementsProvider =
    NotifierProvider<LocallyReadAnnouncementsNotifier, Set<CourseTopicKey>>(
      LocallyReadAnnouncementsNotifier.new,
    );

/// Coordinates forced network refreshes and mark-read actions for course
/// detail and tab screens.
class CourseDetailActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> refreshCourseAndTabs(int courseId) async {
    ref.read(_courseDetailForceNetworkProvider).add(courseId);
    ref.read(_courseTabsForceNetworkProvider).add(courseId);
    ref.invalidate(courseDetailProvider(courseId));
    ref.invalidate(courseTabsProvider(courseId));
    await Future.wait([
      ref.read(courseTabsProvider(courseId).future).catchError((_) {
        return const StreamSnapshot<List<CourseTab>>(
          data: [],
          isRefreshing: false,
        );
      }),
      ref.read(courseDetailProvider(courseId).future).catchError((_) {
        return StreamSnapshot<Course>(
          data: Course(id: courseId, name: ''),
          isRefreshing: false,
        );
      }),
    ]);
  }

  Future<void> refreshCourseDetail(int courseId) async {
    ref.read(_courseDetailForceNetworkProvider).add(courseId);
    ref.invalidate(courseDetailProvider(courseId));
    try {
      await ref.read(courseDetailProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshModules(int courseId) async {
    ref.read(_courseModulesForceNetworkProvider).add(courseId);
    ref.invalidate(courseModulesProvider(courseId));
    try {
      await ref.read(courseModulesProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshPages(int courseId) async {
    ref.read(_coursePagesForceNetworkProvider).add(courseId);
    ref.invalidate(coursePagesProvider(courseId));
    try {
      await ref.read(coursePagesProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshPageDetail(int courseId, String pageUrl) async {
    final key = (courseId: courseId, pageUrl: pageUrl);
    ref.read(_coursePageDetailForceNetworkProvider).add(key);
    ref.invalidate(coursePageDetailProvider(key));
    try {
      await ref.read(coursePageDetailProvider(key).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshSyllabus(int courseId) async {
    ref.read(_courseSyllabusForceNetworkProvider).add(courseId);
    ref.invalidate(courseSyllabusProvider(courseId));
    try {
      await ref.read(courseSyllabusProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshAnnouncements(int courseId) async {
    ref.read(_courseAnnouncementsForceNetworkProvider).add(courseId);
    ref.invalidate(courseAnnouncementsProvider(courseId));
    try {
      await ref.read(courseAnnouncementsProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshAnnouncementDetail(int courseId, int topicId) async {
    final key = (courseId: courseId, topicId: topicId);
    ref.read(_courseAnnouncementDetailForceNetworkProvider).add(key);
    ref.invalidate(courseAnnouncementDetailProvider(key));
    try {
      await ref.read(courseAnnouncementDetailProvider(key).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  /// Marks an announcement read on Canvas and refreshes announcement and
  /// course-unread state. Fails silently when offline so reading cached
  /// content is never interrupted.
  Future<void> markAnnouncementRead(int courseId, int topicId) async {
    final key = (courseId: courseId, topicId: topicId);
    try {
      await ref
          .read(canvasClientProvider)
          .discussions
          .markTopicRead(courseId, topicId);
      ref.read(locallyReadAnnouncementsProvider.notifier).markRead(key);
      ref.read(_courseAnnouncementsForceNetworkProvider).add(courseId);
      ref.invalidate(courseAnnouncementsProvider(courseId));
      ref.read(_courseUnreadForceNetworkProvider).add(courseId);
      ref.invalidate(courseUnreadProvider(courseId));
    } catch (_) {
      // Non-fatal: announcement remains readable offline/on transient errors.
    }
  }

  /// Marks [courseUnreadProvider] for a forced network refresh and invalidates
  /// it so the course list unread dot updates after reading discussions.
  void invalidateCourseUnread(int courseId) {
    ref.read(_courseUnreadForceNetworkProvider).add(courseId);
    ref.invalidate(courseUnreadProvider(courseId));
  }
}

/// Provider for course detail and tab refresh/mutation actions.
final courseDetailActionsProvider =
    NotifierProvider<CourseDetailActionsNotifier, void>(
      CourseDetailActionsNotifier.new,
    );
