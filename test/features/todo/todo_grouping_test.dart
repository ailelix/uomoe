import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/todo/todo_grouping.dart';

PlannerItem _item({
  int id = 1,
  String title = 'Item',
  String plannableType = 'assignment',
  DateTime? due,
  bool submitted = false,
  bool graded = false,
  bool needsGrading = false,
  PlannerOverride? override,
}) {
  return PlannerItem(
    plannableType: plannableType,
    plannableId: id,
    title: title,
    courseId: 100,
    contextName: 'COMP101',
    plannableDate: due,
    submitted: submitted,
    graded: graded,
    needsGrading: needsGrading,
    override: override,
  );
}

void main() {
  group('groupTodos', () {
    // 2026-12-04 is a Friday (local calendar date).
    final fridayNoon = DateTime(2026, 12, 4, 12, 0);

    test('places yesterday 23:59 local in overdue', () {
      final item = _item(id: 1, due: DateTime(2026, 12, 3, 23, 59));

      final result = groupTodos([item], fridayNoon, showCompleted: false);

      expect(result, hasLength(1));
      expect(result.first.$1, TodoGroup.overdue);
      expect(result.first.$2, [item]);
    });

    test('places today 00:00 local in today', () {
      final item = _item(id: 2, due: DateTime(2026, 12, 4, 0, 0));

      final result = groupTodos([item], fridayNoon, showCompleted: false);

      expect(result, hasLength(1));
      expect(result.first.$1, TodoGroup.today);
      expect(result.first.$2, [item]);
    });

    test('places tomorrow local in tomorrow', () {
      final item = _item(id: 3, due: DateTime(2026, 12, 5, 18, 30));

      final result = groupTodos([item], fridayNoon, showCompleted: false);

      expect(result, hasLength(1));
      expect(result.first.$1, TodoGroup.tomorrow);
      expect(result.first.$2, [item]);
    });

    test('places Sunday 23:59 of this week in thisWeek when now is Friday', () {
      final sundayLate = _item(id: 4, due: DateTime(2026, 12, 6, 23, 59));

      final result = groupTodos([sundayLate], fridayNoon, showCompleted: false);

      expect(result, hasLength(1));
      expect(result.first.$1, TodoGroup.thisWeek);
      expect(result.first.$2, [sundayLate]);
    });

    test('places next Monday 00:00 in later when now is Friday', () {
      final nextMonday = _item(id: 5, due: DateTime(2026, 12, 7, 0, 0));

      final result = groupTodos([nextMonday], fridayNoon, showCompleted: false);

      expect(result, hasLength(1));
      expect(result.first.$1, TodoGroup.later);
      expect(result.first.$2, [nextMonday]);
    });

    test('when now is Sunday, Monday is tomorrow (not thisWeek) and Tuesday is later', () {
      // 2026-12-06 is Sunday.
      final sundayNoon = DateTime(2026, 12, 6, 12, 0);
      final monday = _item(id: 10, due: DateTime(2026, 12, 7, 9, 0));
      final tuesday = _item(id: 11, due: DateTime(2026, 12, 8, 9, 0));

      final result = groupTodos(
        [tuesday, monday],
        sundayNoon,
        showCompleted: false,
      );

      expect(result.map((e) => e.$1).toList(), [
        TodoGroup.tomorrow,
        TodoGroup.later,
      ]);
      expect(result[0].$2, [monday]);
      expect(result[1].$2, [tuesday]);
    });

    test('hides completed items unless showCompleted is true', () {
      final active = _item(id: 1, due: DateTime(2026, 12, 4, 15, 0));
      final overrideDone = _item(
        id: 2,
        due: DateTime(2026, 12, 4, 16, 0),
        override: const PlannerOverride(id: 99, markedComplete: true),
      );
      final submitted = _item(
        id: 3,
        due: DateTime(2026, 12, 4, 17, 0),
        submitted: true,
      );
      final graded = _item(
        id: 4,
        due: DateTime(2026, 12, 4, 18, 0),
        graded: true,
      );
      final needsGrading = _item(
        id: 5,
        due: DateTime(2026, 12, 4, 19, 0),
        needsGrading: true,
      );
      final overrideUnmarked = _item(
        id: 6,
        due: DateTime(2026, 12, 4, 20, 0),
        override: const PlannerOverride(id: 100, markedComplete: false),
      );

      final hidden = groupTodos(
        [active, overrideDone, submitted, graded, needsGrading, overrideUnmarked],
        fridayNoon,
        showCompleted: false,
      );
      expect(hidden, hasLength(1));
      expect(hidden.first.$1, TodoGroup.today);
      expect(hidden.first.$2, [active, overrideUnmarked]);

      final shown = groupTodos(
        [active, overrideDone, submitted, graded, needsGrading, overrideUnmarked],
        fridayNoon,
        showCompleted: true,
      );
      expect(shown, hasLength(1));
      expect(shown.first.$2, [
        active,
        overrideDone,
        submitted,
        graded,
        needsGrading,
        overrideUnmarked,
      ]);
    });

    test('maintains canonical group order, ascending due order, and omits empty groups', () {
      final later2 = _item(id: 1, due: DateTime(2026, 12, 10, 14, 0));
      final later1 = _item(id: 2, due: DateTime(2026, 12, 8, 9, 0));
      final undated = _item(id: 3, due: null);
      final today2 = _item(id: 4, due: DateTime(2026, 12, 4, 23, 59));
      final today1 = _item(id: 5, due: DateTime(2026, 12, 4, 8, 0));
      final overdue2 = _item(id: 6, due: DateTime(2026, 12, 3, 22, 0));
      final overdue1 = _item(id: 7, due: DateTime(2026, 12, 1, 10, 0));

      final result = groupTodos(
        [later2, undated, today2, overdue2, later1, today1, overdue1],
        fridayNoon,
        showCompleted: false,
      );

      // tomorrow and thisWeek are empty and must be omitted.
      expect(result.map((e) => e.$1).toList(), [
        TodoGroup.overdue,
        TodoGroup.today,
        TodoGroup.later,
      ]);
      expect(result[0].$2, [overdue1, overdue2]);
      expect(result[1].$2, [today1, today2]);
      expect(result[2].$2, [later1, later2, undated]);
    });

    test('returns empty list when all items are hidden or input is empty', () {
      expect(groupTodos(const [], fridayNoon, showCompleted: false), isEmpty);

      final done = _item(
        id: 1,
        due: DateTime(2026, 12, 4, 15, 0),
        submitted: true,
      );
      expect(groupTodos([done], fridayNoon, showCompleted: false), isEmpty);
    });

    test('handles UTC due timestamps by converting to local calendar days', () {
      final localMidnightToday = DateTime(2026, 12, 4, 0, 0);
      final localBeforeMidnightYesterday = DateTime(2026, 12, 3, 23, 59);
      final todayUtc = _item(id: 1, due: localMidnightToday.toUtc());
      final yesterdayUtc = _item(
        id: 2,
        due: localBeforeMidnightYesterday.toUtc(),
      );

      final result = groupTodos(
        [todayUtc, yesterdayUtc],
        fridayNoon.toUtc(),
        showCompleted: false,
      );

      expect(result.map((e) => e.$1).toList(), [
        TodoGroup.overdue,
        TodoGroup.today,
      ]);
      expect(result[0].$2, [yesterdayUtc]);
      expect(result[1].$2, [todayUtc]);
    });
  });
}
