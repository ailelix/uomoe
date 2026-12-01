import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Computes the ordered list of visible courses by merging Canvas favourites
/// and per-course local overrides (spec §6.4, Review Focus 1).
///
/// Rules:
/// - Overrides whose `courseId` is not present in [all] are ignored.
/// - If there are no favourites and no active overrides, all courses in [all]
///   are returned in API order (Review Focus 1).
/// - Courses with an override follow its `visible` flag and sort ascending by
///   `order` (breaking ties by API order), appearing before non-overridden
///   courses.
/// - Courses without an override are visible iff their `id` is in
///   [favoriteIds], and follow the overridden courses in API order.
List<Course> orderedVisibleCourses({
  required List<Course> all,
  required Set<int> favoriteIds,
  required List<CourseOverride> overrides,
}) {
  final validIds = {for (final course in all) course.id};
  final overrideById = <int, CourseOverride>{};
  for (final override in overrides) {
    if (validIds.contains(override.courseId)) {
      overrideById[override.courseId] = override;
    }
  }

  if (favoriteIds.isEmpty && overrideById.isEmpty) {
    return List<Course>.of(all);
  }

  final overriddenVisible = <({Course course, int order, int apiIndex})>[];
  final nonOverriddenFavorites = <Course>[];

  for (var i = 0; i < all.length; i++) {
    final course = all[i];
    final override = overrideById[course.id];
    if (override != null) {
      if (override.visible) {
        overriddenVisible.add((
          course: course,
          order: override.order,
          apiIndex: i,
        ));
      }
    } else if (favoriteIds.contains(course.id)) {
      nonOverriddenFavorites.add(course);
    }
  }

  overriddenVisible.sort((a, b) {
    final byOrder = a.order.compareTo(b.order);
    if (byOrder != 0) return byOrder;
    return a.apiIndex.compareTo(b.apiIndex);
  });

  return [
    for (final entry in overriddenVisible) entry.course,
    ...nonOverriddenFavorites,
  ];
}

/// Builds a complete list of [CourseOverride] entries from the user's edited
/// order and checked visibility set in Manage Courses (spec §6.8).
List<CourseOverride> overridesAfterEdit(
  List<Course> displayedOrder,
  Set<int> checkedIds,
) {
  return [
    for (var i = 0; i < displayedOrder.length; i++)
      CourseOverride(
        courseId: displayedOrder[i].id,
        visible: checkedIds.contains(displayedOrder[i].id),
        order: i,
      ),
  ];
}

/// Orders all current courses for the Manage Courses page: visible (checked)
/// courses first in [orderedVisibleCourses] order, followed by hidden
/// (unchecked) courses (overridden hidden courses sorted by `order`, then
/// remaining hidden courses in API order).
List<Course> orderedCoursesForManage({
  required List<Course> all,
  required Set<int> favoriteIds,
  required List<CourseOverride> overrides,
}) {
  final visible = orderedVisibleCourses(
    all: all,
    favoriteIds: favoriteIds,
    overrides: overrides,
  );
  final visibleIds = {for (final course in visible) course.id};

  final overrideById = <int, CourseOverride>{};
  for (final override in overrides) {
    overrideById[override.courseId] = override;
  }

  final hiddenOverridden = <({Course course, int order, int apiIndex})>[];
  final hiddenNonOverridden = <Course>[];

  for (var i = 0; i < all.length; i++) {
    final course = all[i];
    if (visibleIds.contains(course.id)) continue;
    final override = overrideById[course.id];
    if (override != null) {
      hiddenOverridden.add((
        course: course,
        order: override.order,
        apiIndex: i,
      ));
    } else {
      hiddenNonOverridden.add(course);
    }
  }

  hiddenOverridden.sort((a, b) {
    final byOrder = a.order.compareTo(b.order);
    if (byOrder != 0) return byOrder;
    return a.apiIndex.compareTo(b.apiIndex);
  });

  return [
    ...visible,
    for (final entry in hiddenOverridden) entry.course,
    ...hiddenNonOverridden,
  ];
}
