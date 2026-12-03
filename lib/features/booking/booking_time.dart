import 'package:uomoe/core/uomoe_core.dart';

const List<List<int>> _startMinuteTable = [
  [0, 15, 30, 45],
  [0, 30],
  [0],
  [30],
  [15, 45],
  [0, 10, 20, 30, 40, 50],
  [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55],
  [15],
];

class TimeGrid {
  const TimeGrid({
    required this.startMinutes,
    required this.stepMinutes,
    required this.dayStartMinute,
    required this.dayEndMinute,
  });

  final List<int> startMinutes;
  final int stepMinutes;
  final int dayStartMinute;
  final int dayEndMinute;

  factory TimeGrid.fromCalendar(CalendarOptions calendar) {
    final index = calendar.bookingTimes;
    final starts = index >= 0 && index < _startMinuteTable.length
        ? _startMinuteTable[index]
        : const [0, 30];
    final step = starts.length > 1 ? starts[1] - starts[0] : 60;
    return TimeGrid(
      startMinutes: List.unmodifiable(starts),
      stepMinutes: step,
      dayStartMinute: _minutesOfDay(calendar.startTime),
      dayEndMinute: _minutesOfDay(calendar.endTime),
    );
  }
}

int _minutesOfDay(String hhmm) {
  final parts = hhmm.split(':');
  final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
  final minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  return hour * 60 + minute;
}

class LondonDay {
  const LondonDay(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  int get weekday => DateTime.utc(year, month, day).weekday;

  DateTime get startInstant => londonToInstant(year, month, day);
  DateTime get endInstant => addDays(1).startInstant;

  LondonDay addDays(int days) {
    final next = DateTime.utc(year, month, day).add(Duration(days: days));
    return LondonDay(next.year, next.month, next.day);
  }

  static LondonDay of(DateTime instant) {
    final wall = toLondonWallClock(instant);
    return LondonDay(wall.year, wall.month, wall.day);
  }

  @override
  bool operator ==(Object other) =>
      other is LondonDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}

class TimeRange {
  const TimeRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get length => end.difference(start);
}

DateTime _instantAtMinute(LondonDay day, int minuteOfDay) {
  if (minuteOfDay >= 1440) return day.addDays(1).startInstant;
  return londonToInstant(
    day.year,
    day.month,
    day.day,
    minuteOfDay ~/ 60,
    minuteOfDay % 60,
  );
}

List<DateTime> slotStarts(TimeGrid grid, LondonDay day) {
  return [
    for (var minute = 0; minute < 1440; minute++)
      if (minute >= grid.dayStartMinute &&
          minute < grid.dayEndMinute &&
          grid.startMinutes.contains(minute % 60))
        _instantAtMinute(day, minute),
  ];
}

enum SegmentKind { free, booked, closed, past }

class Segment {
  const Segment({required this.start, required this.end, required this.kind});

  final DateTime start;
  final DateTime end;
  final SegmentKind kind;

  @override
  String toString() => 'Segment($start-$end, $kind)';
}

List<Segment> daySegments({
  required List<BusyTime> busy,
  required TimeGrid grid,
  required LondonDay day,
  required DateTime now,
}) {
  final windowStart = _instantAtMinute(day, grid.dayStartMinute);
  final windowEnd = _instantAtMinute(day, grid.dayEndMinute);
  if (!windowEnd.isAfter(windowStart)) return const [];

  final boundaries = <DateTime>{windowStart, windowEnd};
  if (now.isAfter(windowStart) && now.isBefore(windowEnd)) {
    boundaries.add(now);
  }

  final clipped = <(DateTime, DateTime, SegmentKind)>[];
  for (final entry in busy) {
    final start = entry.start.isBefore(windowStart) ? windowStart : entry.start;
    final end = entry.end.isAfter(windowEnd) ? windowEnd : entry.end;
    if (!end.isAfter(start)) continue;
    final kind = entry.kind == BusyTimeKind.template
        ? SegmentKind.closed
        : SegmentKind.booked;
    clipped.add((start, end, kind));
    boundaries.add(start);
    boundaries.add(end);
  }

  final ordered = boundaries.toList()..sort();
  final segments = <Segment>[];
  for (var i = 0; i + 1 < ordered.length; i++) {
    final start = ordered[i];
    final end = ordered[i + 1];
    if (!end.isAfter(start)) continue;

    var kind = SegmentKind.free;
    for (final entry in clipped) {
      if (entry.$3 == SegmentKind.booked &&
          entry.$1.isBefore(end) &&
          entry.$2.isAfter(start)) {
        kind = SegmentKind.booked;
        break;
      }
    }
    if (kind == SegmentKind.free) {
      for (final entry in clipped) {
        if (entry.$3 == SegmentKind.closed &&
            entry.$1.isBefore(end) &&
            entry.$2.isAfter(start)) {
          kind = SegmentKind.closed;
          break;
        }
      }
    }
    if (!end.isAfter(now)) {
      kind = SegmentKind.past;
    }

    if (segments.isNotEmpty && segments.last.kind == kind) {
      final last = segments.removeLast();
      segments.add(Segment(start: last.start, end: end, kind: kind));
    } else {
      segments.add(Segment(start: start, end: end, kind: kind));
    }
  }
  return segments;
}

bool isRangeFree(List<Segment> segments, TimeRange range) {
  if (!range.end.isAfter(range.start)) return false;
  for (final segment in segments) {
    if (segment.kind != SegmentKind.free) continue;
    if (!range.start.isBefore(segment.start) &&
        !range.end.isAfter(segment.end)) {
      return true;
    }
  }
  return false;
}

({LondonDay day, TimeRange range}) defaultSelection(
  TimeGrid grid,
  DateTime now,
) {
  final today = LondonDay.of(now);
  final todaySlots = slotStarts(grid, today);
  for (final start in todaySlots) {
    if (start.isBefore(now)) continue;
    final end = start.add(const Duration(minutes: 60));
    final dayEnd = _instantAtMinute(today, grid.dayEndMinute);
    return (
      day: today,
      range: TimeRange(start: start, end: end.isAfter(dayEnd) ? dayEnd : end),
    );
  }

  final tomorrow = today.addDays(1);
  final slots = slotStarts(grid, tomorrow);
  final start = slots.isNotEmpty
      ? slots.first
      : _instantAtMinute(tomorrow, grid.dayStartMinute);
  final dayEnd = _instantAtMinute(tomorrow, grid.dayEndMinute);
  final end = start.add(const Duration(minutes: 60));
  return (
    day: tomorrow,
    range: TimeRange(start: start, end: end.isAfter(dayEnd) ? dayEnd : end),
  );
}

TimeRange dragRange(
  TimeGrid grid,
  LondonDay day,
  DateTime anchor,
  DateTime current,
) {
  final slots = slotStarts(grid, day);
  if (slots.isEmpty) {
    return TimeRange(start: anchor, end: anchor);
  }

  int indexAt(DateTime instant) {
    if (!instant.isAfter(slots.first)) return 0;
    for (var i = 0; i < slots.length; i++) {
      final next = i + 1 < slots.length
          ? slots[i + 1]
          : slots.last.add(Duration(minutes: grid.stepMinutes));
      if (!instant.isBefore(slots[i]) && instant.isBefore(next)) return i;
    }
    return slots.length - 1;
  }

  final anchorIndex = indexAt(anchor);
  final currentIndex = indexAt(current);
  final lower = anchorIndex < currentIndex ? anchorIndex : currentIndex;
  final upper = anchorIndex > currentIndex ? anchorIndex : currentIndex;
  final dayEnd = _instantAtMinute(day, grid.dayEndMinute);
  var end = slots[upper].add(Duration(minutes: grid.stepMinutes));
  if (end.isAfter(dayEnd)) end = dayEnd;
  return TimeRange(start: slots[lower], end: end);
}

TimeRange gapSelection(
  List<Segment> segments,
  DateTime tappedSlotStart,
  Duration currentLength,
) {
  var end = tappedSlotStart.add(currentLength);
  for (final segment in segments) {
    if (!segment.end.isAfter(tappedSlotStart)) continue;
    if (!segment.start.isBefore(end)) break;
    if (segment.kind != SegmentKind.free) {
      if (segment.start.isBefore(end)) end = segment.start;
      break;
    }
    if (segment.end.isBefore(end)) end = segment.end;
  }
  if (end.isBefore(tappedSlotStart)) end = tappedSlotStart;
  return TimeRange(start: tappedSlotStart, end: end);
}

/// Slot starts of [day] that have not begun yet at [now].
List<DateTime> _openSlotStarts(TimeGrid grid, LondonDay day, DateTime now) => [
  for (final slot in slotStarts(grid, day))
    if (!slot.isBefore(now)) slot,
];

DateTime? _nearest(Iterable<DateTime> candidates, DateTime target) {
  DateTime? best;
  Duration? bestDistance;
  for (final c in candidates) {
    final distance = c.difference(target).abs();
    if (bestDistance == null || distance < bestDistance) {
      best = c;
      bestDistance = distance;
    }
  }
  return best;
}

/// Moves only the start of [range] to the slot start nearest [pointer],
/// keeping at least one step before the end and never before [now].
TimeRange resizeRangeStart(
  TimeGrid grid,
  LondonDay day,
  TimeRange range,
  DateTime pointer, {
  required DateTime now,
}) {
  final start = _nearest(
    _openSlotStarts(grid, day, now).where((s) => s.isBefore(range.end)),
    pointer,
  );
  return start == null ? range : TimeRange(start: start, end: range.end);
}

/// Moves only the end of [range] to the boundary nearest [pointer]: a later
/// slot start or the end of the bookable day.
TimeRange resizeRangeEnd(
  TimeGrid grid,
  LondonDay day,
  TimeRange range,
  DateTime pointer, {
  required DateTime now,
}) {
  final dayEnd = _instantAtMinute(day, grid.dayEndMinute);
  final end = _nearest(
    [...slotStarts(grid, day), dayEnd].where((b) => b.isAfter(range.start)),
    pointer,
  );
  return end == null ? range : TimeRange(start: range.start, end: end);
}

/// Slides [range] by [delta] without changing its length, snapped to a slot
/// start and kept inside the bookable, not-yet-started part of the day.
TimeRange shiftRange(
  TimeGrid grid,
  LondonDay day,
  TimeRange range,
  Duration delta, {
  required DateTime now,
}) {
  final dayEnd = _instantAtMinute(day, grid.dayEndMinute);
  final length = range.length;
  final start = _nearest(
    _openSlotStarts(
      grid,
      day,
      now,
    ).where((s) => !s.add(length).isAfter(dayEnd)),
    range.start.add(delta),
  );
  return start == null
      ? range
      : TimeRange(start: start, end: start.add(length));
}

/// Whether [a] and [b] share any time (touching ends do not count).
bool rangesOverlap(TimeRange a, TimeRange b) =>
    a.start.isBefore(b.end) && b.start.isBefore(a.end);

/// The student's booked time per resource ID, one range per occurrence.
Map<String, List<TimeRange>> ownBookingsByResource(List<Booking> bookings) {
  final result = <String, List<TimeRange>>{};
  for (final booking in bookings) {
    final ranges = booking.occurrences.isEmpty
        ? [TimeRange(start: booking.start, end: booking.end)]
        : [
            for (final o in booking.occurrences)
              TimeRange(start: o.start, end: o.end),
          ];
    for (final resource in booking.resources) {
      result.putIfAbsent(resource.identity, () => []).addAll(ranges);
    }
  }
  return result;
}
