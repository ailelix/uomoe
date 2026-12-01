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
