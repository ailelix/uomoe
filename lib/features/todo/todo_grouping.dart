import 'package:uomoe/core/uomoe_core.dart';

/// Time buckets used to group planner items on the Todo page (spec §6.3).
enum TodoGroup { overdue, today, tomorrow, thisWeek, later }

/// Whether [item] is considered completed on the Todo page.
///
/// An item is treated as completed when the student has marked it complete via
/// a planner override (`override?.markedComplete == true`) or when Canvas
/// reports it as already submitted/graded (`submitted`, `graded`, or
/// `needsGrading`).
bool isTodoCompleted(PlannerItem item) =>
    (item.override?.markedComplete ?? false) ||
    item.submitted ||
    item.graded ||
    item.needsGrading;

/// Groups [items] into [TodoGroup] sections using local calendar days and a
/// Monday–Sunday week containing [now].
///
/// - Completed items (per [isTodoCompleted]) are excluded unless
///   [showCompleted] is `true`.
/// - `overdue`: due strictly before today's local `00:00`.
/// - `today`: due on today's local calendar day.
/// - `tomorrow`: due on tomorrow's local calendar day (even when `now` is
///   Sunday and tomorrow is next Monday).
/// - `thisWeek`: due after tomorrow and strictly before next Monday `00:00`.
/// - `later`: due on or after next Monday `00:00` (and after tomorrow), or
///   items without a `plannableDate`.
/// - Within each group, items are ordered by ascending due time (preserving
///   input order on ties; undated items appear last).
/// - Empty groups are omitted, and non-empty groups appear in [TodoGroup]
///   declaration order.
List<(TodoGroup, List<PlannerItem>)> groupTodos(
  List<PlannerItem> items,
  DateTime now, {
  required bool showCompleted,
}) {
  final localNow = now.toLocal();
  final startOfToday = DateTime(localNow.year, localNow.month, localNow.day);
  final startOfTomorrow = DateTime(
    localNow.year,
    localNow.month,
    localNow.day + 1,
  );
  final startOfDayAfterTomorrow = DateTime(
    localNow.year,
    localNow.month,
    localNow.day + 2,
  );
  final daysUntilNextMonday = 8 - localNow.weekday;
  final startOfNextWeek = DateTime(
    localNow.year,
    localNow.month,
    localNow.day + daysUntilNextMonday,
  );

  final buckets = <TodoGroup, List<(int, PlannerItem)>>{
    for (final group in TodoGroup.values) group: [],
  };

  for (var index = 0; index < items.length; index++) {
    final item = items[index];
    if (!showCompleted && isTodoCompleted(item)) {
      continue;
    }

    final due = item.plannableDate?.toLocal();
    final TodoGroup group;
    if (due == null) {
      group = TodoGroup.later;
    } else if (due.isBefore(startOfToday)) {
      group = TodoGroup.overdue;
    } else if (due.isBefore(startOfTomorrow)) {
      group = TodoGroup.today;
    } else if (due.isBefore(startOfDayAfterTomorrow)) {
      group = TodoGroup.tomorrow;
    } else if (due.isBefore(startOfNextWeek)) {
      group = TodoGroup.thisWeek;
    } else {
      group = TodoGroup.later;
    }

    buckets[group]!.add((index, item));
  }

  final result = <(TodoGroup, List<PlannerItem>)>[];
  for (final group in TodoGroup.values) {
    final entries = buckets[group]!;
    if (entries.isEmpty) continue;

    entries.sort((a, b) {
      final dueA = a.$2.plannableDate;
      final dueB = b.$2.plannableDate;
      if (dueA == null && dueB == null) return a.$1.compareTo(b.$1);
      if (dueA == null) return 1;
      if (dueB == null) return -1;
      final cmp = dueA.compareTo(dueB);
      return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
    });

    result.add((group, [for (final entry in entries) entry.$2]));
  }

  return result;
}
