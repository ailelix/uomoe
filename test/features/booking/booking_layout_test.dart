import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/booking/booking_type_page.dart';

void main() {
  group('bookingPaneLayoutFor', () {
    // MECD / Engineering A floor 1, from assets/floor_plans/ENGA.json.
    const mecdFloor = Size(114.87, 36.9);
    // Main Library floor 1 is not long enough to need the stacked layout.
    const libraryFloor = Size(46.44, 19.61);

    test('long floors stack the map above the timeline in portrait', () {
      expect(
        bookingPaneLayoutFor(
          floorSize: mecdFloor,
          orientation: Orientation.portrait,
        ),
        BookingPaneLayout.mapAboveTimeline,
      );
    });

    test('long floors keep both panes side by side in landscape', () {
      expect(
        bookingPaneLayoutFor(
          floorSize: mecdFloor,
          orientation: Orientation.landscape,
        ),
        BookingPaneLayout.sideBySide,
      );
    });

    test('shorter floors stay side by side in both orientations', () {
      for (final orientation in Orientation.values) {
        expect(
          bookingPaneLayoutFor(
            floorSize: libraryFloor,
            orientation: orientation,
          ),
          BookingPaneLayout.sideBySide,
          reason: '$orientation',
        );
      }
    });

    test('a zero-height floor does not divide by zero', () {
      expect(
        bookingPaneLayoutFor(
          floorSize: const Size(10, 0),
          orientation: Orientation.portrait,
        ),
        BookingPaneLayout.sideBySide,
      );
    });
  });
}
