import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  test('winter is GMT', () {
    expect(
      londonToInstant(2026, 12, 7, 19),
      DateTime.utc(2026, 12, 7, 19),
    );
  });

  test('summer is BST', () {
    expect(
      londonToInstant(2026, 7, 1, 9),
      DateTime.utc(2026, 7, 1, 8),
    );
  });

  test('wall clock round trip on BST start day', () {
    expect(
      toLondonWallClock(DateTime.utc(2026, 3, 29, 1)),
      DateTime.utc(2026, 3, 29, 2),
    );
  });

  test('BST end day has 25 hours', () {
    expect(
      londonToInstant(2026, 10, 26)
          .difference(londonToInstant(2026, 10, 25)),
      const Duration(hours: 25),
    );
  });

  test('BST start day has 23 hours', () {
    expect(
      londonToInstant(2026, 3, 30).difference(londonToInstant(2026, 3, 29)),
      const Duration(hours: 23),
    );
  });

  test('nonexistent BST start 01:xx is read as +01:00', () {
    expect(
      londonToInstant(2026, 3, 29, 1, 30),
      DateTime.utc(2026, 3, 29, 0, 30),
    );
  });
}
