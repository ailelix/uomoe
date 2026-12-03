import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/booking/booking_time.dart';
import 'package:uomoe/features/booking/timeline_view.dart';

// The track runs from x = 76 (label column) to 448 (476 minus the 28 px
// check column): 08:00–20:00, so 31 px per hour. Header is y 0–44, the first
// room row y 45–89.
const double _x0 = 76;
const double _perHour = 31;
double _x(int hour, [int minute = 0]) =>
    _x0 + (hour - 8 + minute / 60) * _perHour;

DateTime _at(int h, [int m = 0]) => londonToInstant(2026, 12, 7, h, m);

Future<TimeRange Function()> _pump(
  WidgetTester tester,
  TimeRange initial,
) async {
  const calendar = CalendarOptions(
    startTime: '08:00',
    endTime: '20:00',
    showWeekends: true,
    bookingTimes: 1,
    spanMultipleDays: false,
    useCustom: true,
  );
  var selection = initial;
  await tester.binding.setSurfaceSize(const Size(476, 400));
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(platform: TargetPlatform.linux),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => TimelineView(
            grid: TimeGrid.fromCalendar(calendar),
            day: const LondonDay(2026, 12, 7),
            now: DateTime.utc(2026, 12, 1),
            rows: [
              TimelineRow(
                resource: const RbResource(identity: 'r', name: 'Room'),
                label: 'G01',
                capacity: 4,
                segments: const AsyncData([]),
              ),
            ],
            selection: selection,
            selectedResourceId: null,
            onSelectionChanged: (r) => setState(() => selection = r),
            onRowTap: (_, _) {},
          ),
        ),
      ),
    ),
  );
  return () => selection;
}

Future<void> _drag(WidgetTester tester, Offset from, Offset to) async {
  final gesture = await tester.startGesture(from);
  const steps = 6;
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  // Regression: the header's drag state used to live in a LayoutBuilder
  // closure, so the first selection change reset it and a drag only ever
  // selected one cell.
  testWidgets('dragging across empty axis draws a new range', (tester) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(8), end: _at(9)),
    );
    await _drag(tester, Offset(_x(10, 10), 30), Offset(_x(13, 10), 30));

    expect(selection().start, _at(10));
    expect(selection().end, _at(13, 30));
  });

  testWidgets('dragging the left edge moves only the start', (tester) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(10), end: _at(12)),
    );
    await _drag(tester, Offset(_x(10), 32), Offset(_x(9), 32));

    expect(selection().start, _at(9));
    expect(selection().end, _at(12));
  });

  testWidgets('dragging the right edge moves only the end', (tester) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(10), end: _at(12)),
    );
    await _drag(tester, Offset(_x(12), 32), Offset(_x(14, 30), 32));

    expect(selection().start, _at(10));
    expect(selection().end, _at(14, 30));
  });

  testWidgets('dragging the time chip slides the range keeping its length', (
    tester,
  ) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(10), end: _at(12)),
    );
    // The chip is centred over the band near the top of the header.
    await _drag(tester, Offset(_x(11), 10), Offset(_x(13), 10));

    expect(selection().start, _at(12));
    expect(selection().end, _at(14));
  });

  testWidgets('band edges can also be dragged inside a room row', (
    tester,
  ) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(10), end: _at(12)),
    );
    await _drag(tester, Offset(_x(12), 67), Offset(_x(13), 67));

    expect(selection().start, _at(10));
    expect(selection().end, _at(13));
  });

  testWidgets('a horizontal swipe on a row outside the band changes nothing', (
    tester,
  ) async {
    final selection = await _pump(
      tester,
      TimeRange(start: _at(10), end: _at(12)),
    );
    await _drag(tester, Offset(_x(15), 67), Offset(_x(17), 67));

    expect(selection().start, _at(10));
    expect(selection().end, _at(12));
  });
}
