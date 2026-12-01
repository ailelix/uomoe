import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/resource_booker/models/booking.dart';

NewBooking _booking(DateTime start, DateTime end) => NewBooking(
      bookingTypeId: 'bt',
      name: 'Study group',
      start: start,
      end: end,
      resources: const [NewBookingResource(identity: 'room')],
    );

void main() {
  test('local start/end are sent as the same instant in UTC with Z suffix', () {
    // A picker gives local DateTimes; the instant must survive whatever the
    // device time zone is.
    final start = DateTime.utc(2026, 7, 1, 9, 30).toLocal();
    final end = DateTime.utc(2026, 7, 1, 10, 30).toLocal();

    final json = _booking(start, end).toJson();

    expect(json['StartDateTime'], '2026-07-01T09:30:00Z');
    expect(json['EndDateTime'], '2026-07-01T10:30:00Z');
    expect(json['Timezone'], '+01:00');
  });

  test('UTC input is kept and truncated to the minute', () {
    final json = _booking(
      DateTime.utc(2026, 12, 2, 14, 5, 45, 123),
      DateTime.utc(2026, 12, 2, 15, 5),
    ).toJson();

    expect(json['StartDateTime'], '2026-12-02T14:05:00Z');
    expect(json['EndDateTime'], '2026-12-02T15:05:00Z');
    expect(json['Timezone'], '+00:00');
  });
}
