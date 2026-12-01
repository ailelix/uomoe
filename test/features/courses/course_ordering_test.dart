import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_ordering.dart';

Course _course(int id, [String? name]) {
  return Course(
    id: id,
    name: name ?? 'Course $id',
    courseCode: 'COMP$id',
  );
}

void main() {
  group('orderedVisibleCourses', () {
    final c1 = _course(1);
    final c2 = _course(2);
    final c3 = _course(3);
    final c4 = _course(4);
    final all = [c1, c2, c3, c4];

    test('overrides win over favourites for both showing and hiding', () {
      final result = orderedVisibleCourses(
        all: all,
        favoriteIds: {1, 2},
        overrides: const [
          CourseOverride(courseId: 1, visible: false, order: 0),
          CourseOverride(courseId: 3, visible: true, order: 1),
        ],
      );

      // c1 is favourited but hidden by override.
      // c3 is not favourited but shown by override, and comes first.
      // c2 has no override and is favourited, so it follows in API order.
      // c4 has no override and is not favourited, so it is hidden.
      expect(result.map((c) => c.id).toList(), [3, 2]);
    });

    test('overridden courses sort ascending by order before non-overridden favourites in API order', () {
      final result = orderedVisibleCourses(
        all: all,
        favoriteIds: {1, 2, 4},
        overrides: const [
          CourseOverride(courseId: 3, visible: true, order: 10),
          CourseOverride(courseId: 4, visible: true, order: 2),
        ],
      );

      // Overridden visible: c4 (order 2), c3 (order 10).
      // Remaining favourites in API order: c1, c2.
      expect(result.map((c) => c.id).toList(), [4, 3, 1, 2]);
    });

    test('Review Focus 1: no favourites and no overrides shows all courses in API order', () {
      final result = orderedVisibleCourses(
        all: all,
        favoriteIds: const {},
        overrides: const [],
      );

      expect(result.map((c) => c.id).toList(), [1, 2, 3, 4]);
    });

    test('ignores stale overrides for courses no longer in all', () {
      final result = orderedVisibleCourses(
        all: [c1, c2],
        favoriteIds: {2},
        overrides: const [
          CourseOverride(courseId: 999, visible: true, order: 0),
          CourseOverride(courseId: 888, visible: false, order: 1),
        ],
      );

      expect(result.map((c) => c.id).toList(), [2]);
    });

    test('falls back to all courses when favourites are empty and all overrides are stale', () {
      final result = orderedVisibleCourses(
        all: [c1, c2],
        favoriteIds: const {},
        overrides: const [
          CourseOverride(courseId: 999, visible: true, order: 0),
        ],
      );

      expect(result.map((c) => c.id).toList(), [1, 2]);
    });

    test('returns empty list when user explicitly hides every current course', () {
      final result = orderedVisibleCourses(
        all: [c1, c2],
        favoriteIds: const {},
        overrides: const [
          CourseOverride(courseId: 1, visible: false, order: 0),
          CourseOverride(courseId: 2, visible: false, order: 1),
        ],
      );

      expect(result, isEmpty);
    });
  });

  group('overridesAfterEdit', () {
    final c1 = _course(1);
    final c2 = _course(2);
    final c3 = _course(3);

    test('produces one override per displayed course with order equal to index and visible matching checkedIds', () {
      final overrides = overridesAfterEdit([c3, c1, c2], {3, 2});

      expect(overrides, const [
        CourseOverride(courseId: 3, visible: true, order: 0),
        CourseOverride(courseId: 1, visible: false, order: 1),
        CourseOverride(courseId: 2, visible: true, order: 2),
      ]);
    });

    test('round trip with orderedVisibleCourses reproduces the displayed checked order', () {
      final displayedOrder = [c3, c1, c2];
      final checkedIds = {3, 2};

      final overrides = overridesAfterEdit(displayedOrder, checkedIds);
      final visible = orderedVisibleCourses(
        all: [c1, c2, c3],
        favoriteIds: {1},
        overrides: overrides,
      );

      expect(visible.map((c) => c.id).toList(), [3, 2]);
    });
  });

  group('orderedCoursesForManage', () {
    final c1 = _course(1);
    final c2 = _course(2);
    final c3 = _course(3);
    final c4 = _course(4);

    test('places orderedVisibleCourses first followed by unchecked courses', () {
      final result = orderedCoursesForManage(
        all: [c1, c2, c3, c4],
        favoriteIds: {2},
        overrides: const [
          CourseOverride(courseId: 4, visible: true, order: 0),
          CourseOverride(courseId: 3, visible: false, order: 1),
          CourseOverride(courseId: 1, visible: false, order: 2),
        ],
      );

      // Checked (orderedVisibleCourses): c4 (overridden visible), c2 (fav).
      // Unchecked: c3 (overridden order 1), c1 (overridden order 2).
      expect(result.map((c) => c.id).toList(), [4, 2, 3, 1]);
    });
  });
}
