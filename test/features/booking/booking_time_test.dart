import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/booking/booking_time.dart';

const _gridCalendar = CalendarOptions(
  startTime: '08:00',
  endTime: '21:00',
  bookingTimes: 1,
);

TimeGrid _grid() => TimeGrid.fromCalendar(_gridCalendar);

LondonDay _day() => const LondonDay(2026, 12, 7);

BusyTime _busy(
  BusyTimeKind kind,
  DateTime start,
  int minutes,
) {
  return BusyTime(kind: kind, start: start, durationMinutes: minutes);
}

SegmentKind _kindAt(List<Segment> segments, DateTime instant) {
  return segments
      .firstWhere(
        (s) => !instant.isBefore(s.start) && instant.isBefore(s.end),
      )
      .kind;
}

void main() {
  test('grid index 1 is half-hourly', () {
    final grid = TimeGrid.fromCalendar(
      const CalendarOptions(bookingTimes: 1),
    );
    expect(grid.stepMinutes, 30);
    expect(grid.startMinutes, [0, 30]);
  });

  test('grid index 2 is hourly', () {
    final grid = TimeGrid.fromCalendar(
      const CalendarOptions(bookingTimes: 2),
    );
    expect(grid.stepMinutes, 60);
    expect(grid.startMinutes, [0]);
  });

  test('slotStarts covers 08:00 to 20:30 for 08:00-21:00 half-hourly', () {
    final slots = slotStarts(_grid(), _day());
    expect(slots.length, 26);
    expect(slots.first, DateTime.utc(2026, 12, 7, 8));
    expect(slots.last, DateTime.utc(2026, 12, 7, 20, 30));
  });

  test('segments clip busy times outside the day', () {
    final segments = daySegments(
      busy: [
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 6, 23),
          600,
        ),
      ],
      grid: _grid(),
      day: _day(),
      now: DateTime.utc(2026, 12, 7, 7),
    );

    expect(segments.first.start, DateTime.utc(2026, 12, 7, 8));
    expect(segments.first.end, DateTime.utc(2026, 12, 7, 9));
    expect(segments.first.kind, SegmentKind.booked);
  });

  test('booked wins over closed and past wins over both', () {
    final segments = daySegments(
      busy: [
        _busy(
          BusyTimeKind.template,
          DateTime.utc(2026, 12, 7, 8),
          240,
        ),
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 7, 9),
          60,
        ),
      ],
      grid: _grid(),
      day: _day(),
      now: DateTime.utc(2026, 12, 7, 9, 30),
    );

    expect(_kindAt(segments, DateTime.utc(2026, 12, 7, 8, 30)),
        SegmentKind.past);
    expect(_kindAt(segments, DateTime.utc(2026, 12, 7, 9, 15)),
        SegmentKind.past);
    expect(_kindAt(segments, DateTime.utc(2026, 12, 7, 9, 45)),
        SegmentKind.booked);
    expect(_kindAt(segments, DateTime.utc(2026, 12, 7, 10, 30)),
        SegmentKind.closed);
    expect(_kindAt(segments, DateTime.utc(2026, 12, 7, 12, 30)),
        SegmentKind.free);
  });

  test('adjacent segments of the same kind merge', () {
    final segments = daySegments(
      busy: [
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 7, 10),
          30,
        ),
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 7, 10, 30),
          30,
        ),
      ],
      grid: _grid(),
      day: _day(),
      now: DateTime.utc(2026, 12, 7, 7),
    );

    final booked = segments.where((s) => s.kind == SegmentKind.booked);
    expect(booked.length, 1);
    expect(booked.single.start, DateTime.utc(2026, 12, 7, 10));
    expect(booked.single.end, DateTime.utc(2026, 12, 7, 11));
  });

  test('isRangeFree false when range touches a booked segment', () {
    final segments = daySegments(
      busy: [
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 7, 10),
          60,
        ),
      ],
      grid: _grid(),
      day: _day(),
      now: DateTime.utc(2026, 12, 7, 7),
    );

    expect(
      isRangeFree(
        segments,
        TimeRange(
          start: DateTime.utc(2026, 12, 7, 10, 30),
          end: DateTime.utc(2026, 12, 7, 11, 30),
        ),
      ),
      isFalse,
    );
    expect(
      isRangeFree(
        segments,
        TimeRange(
          start: DateTime.utc(2026, 12, 7, 12),
          end: DateTime.utc(2026, 12, 7, 13),
        ),
      ),
      isTrue,
    );
  });

  test('defaultSelection after calendar end picks tomorrow', () {
    final selection = defaultSelection(
      _grid(),
      DateTime.utc(2026, 12, 7, 21, 30),
    );

    expect(selection.day, const LondonDay(2026, 12, 8));
    expect(selection.range.start, DateTime.utc(2026, 12, 8, 8));
    expect(selection.range.end, DateTime.utc(2026, 12, 8, 9));
  });

  test('defaultSelection snaps to next half hour', () {
    final selection = defaultSelection(
      _grid(),
      DateTime.utc(2026, 12, 7, 10, 24),
    );

    expect(selection.day, _day());
    expect(selection.range.start, DateTime.utc(2026, 12, 7, 10, 30));
    expect(selection.range.end, DateTime.utc(2026, 12, 7, 11, 30));
  });

  test('dragRange backwards includes both cells', () {
    final range = dragRange(
      _grid(),
      _day(),
      DateTime.utc(2026, 12, 7, 14),
      DateTime.utc(2026, 12, 7, 12, 10),
    );

    expect(range.start, DateTime.utc(2026, 12, 7, 12));
    expect(range.end, DateTime.utc(2026, 12, 7, 14, 30));
  });

  group('editing a selected range', () {
    DateTime at(int h, [int m = 0]) => DateTime.utc(2026, 12, 7, h, m);
    final range = TimeRange(start: at(13), end: at(15));
    // A day before the test day: nothing is in the past.
    final earlier = DateTime.utc(2026, 12, 1);

    test('dragging the start edge moves only the start, snapped to the nearest boundary', () {
      final r = resizeRangeStart(_grid(), _day(), range, at(11, 40), now: earlier);
      expect(r.start, at(11, 30));
      expect(r.end, at(15));
    });

    test('the start edge cannot pass the end', () {
      final r = resizeRangeStart(_grid(), _day(), range, at(16), now: earlier);
      expect(r.start, at(14, 30));
      expect(r.end, at(15));
    });

    test('the start edge stops at the first slot not yet started', () {
      final r = resizeRangeStart(_grid(), _day(), range, at(9), now: at(10, 24));
      expect(r.start, at(10, 30));
    });

    test('dragging the end edge moves only the end and can reach the day end', () {
      final longer = resizeRangeEnd(_grid(), _day(), range, at(23), now: earlier);
      expect(longer.start, at(13));
      expect(longer.end, at(21));
      final shorter = resizeRangeEnd(_grid(), _day(), range, at(12), now: earlier);
      expect(shorter.end, at(13, 30));
    });

    test('shifting keeps the length and snaps to a slot start', () {
      final r = shiftRange(_grid(), _day(), range, const Duration(minutes: 70), now: earlier);
      expect(r.start, at(14));
      expect(r.end, at(16));
    });

    test('shifting stops at the day end and at now', () {
      final late = shiftRange(_grid(), _day(), range, const Duration(hours: 10), now: earlier);
      expect(late.start, at(19));
      expect(late.end, at(21));
      final early = shiftRange(_grid(), _day(), range, const Duration(hours: -10), now: at(10, 24));
      expect(early.start, at(10, 30));
      expect(early.end, at(12, 30));
    });
  });

  test('gapSelection shortens to the next booked segment', () {
    final segments = daySegments(
      busy: [
        _busy(
          BusyTimeKind.booking,
          DateTime.utc(2026, 12, 7, 13),
          60,
        ),
      ],
      grid: _grid(),
      day: _day(),
      now: DateTime.utc(2026, 12, 7, 7),
    );

    final range = gapSelection(
      segments,
      DateTime.utc(2026, 12, 7, 12),
      const Duration(hours: 2),
    );

    expect(range.start, DateTime.utc(2026, 12, 7, 12));
    expect(range.end, DateTime.utc(2026, 12, 7, 13));
  });

  test('LondonDay on BST end day spans 25 hours', () {
    const day = LondonDay(2026, 10, 25);
    expect(day.endInstant.difference(day.startInstant),
        const Duration(hours: 25));
  });

  group('own bookings', () {
    DateTime at(int h, [int m = 0]) => DateTime.utc(2026, 12, 7, h, m);
    Booking booking(String room, DateTime start, DateTime end, {List<Occurrence> occurrences = const []}) =>
        Booking(
          identity: 'b-$room-${start.hour}',
          start: start,
          end: end,
          occurrences: occurrences,
          resources: [BookingResourceRef(identity: room)],
        );

    test('groups booked time by room, using occurrences when present', () {
      final byRoom = ownBookingsByResource([
        booking('r1', at(10), at(12)),
        booking('r2', at(9), at(17), occurrences: [
          Occurrence(id: 'o1', start: at(9), end: at(10)),
          Occurrence(id: 'o2', start: at(16), end: at(17)),
        ]),
      ]);

      expect(byRoom['r1']!.single.start, at(10));
      expect([for (final r in byRoom['r2']!) r.start], [at(9), at(16)]);
    });

    test('overlaps is false for ranges that only touch', () {
      final a = TimeRange(start: at(10), end: at(12));
      expect(rangesOverlap(a, TimeRange(start: at(12), end: at(13))), isFalse);
      expect(rangesOverlap(a, TimeRange(start: at(11, 30), end: at(13))), isTrue);
    });
  });
}
