import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

Map<String, Object?> _fixture(String name) =>
    jsonDecode(File('test/fixtures/resource_booker/$name').readAsStringSync())
        as Map<String, Object?>;

List<Map<String, Object?>> _bookingTypesJson() =>
    (jsonDecode(
              File('test/fixtures/resource_booker/booking_types.json')
                  .readAsStringSync(),
            ) as List)
        .cast<Map<String, Object?>>();

void main() {
  late BookingType library;
  late BookingType mecd;
  late RbInstitutionSettings settings;

  setUp(() {
    final types = _bookingTypesJson();
    library = BookingType.fromJson(types[0]);
    mecd = BookingType.fromJson(types[1]);
    settings = RbInstitutionSettings.fromJson(_fixture('institution_settings.json'));
  });

  test('parses CalendarOptions field names', () {
    final calendar = library.calendarOptions!;
    expect(calendar.startTime, '09:00');
    expect(calendar.endTime, '20:00');
    expect(calendar.bookingTimes, 2);
    expect(calendar.useCustom, isFalse);
  });

  test('effectiveCalendar falls back to institution defaults', () {
    final calendar = library.effectiveCalendar(settings);
    expect(calendar.startTime, '08:00');
    expect(calendar.endTime, '21:00');
    expect(calendar.bookingTimes, 1);
  });

  test('effectiveCalendar keeps custom options', () {
    final calendar = mecd.effectiveCalendar(settings);
    expect(calendar.startTime, '08:00');
    expect(calendar.endTime, '19:00');
    expect(calendar.showWeekends, isFalse);
  });

  test('primary rule carries resource groups', () {
    final rule = library.primaryRule!;
    expect(
      rule.resourceGroups.map((g) => g.name),
      ['Main Library', 'Learning Commons'],
    );
    expect(rule.min, 1);
    expect(rule.max, 1);
    expect(rule.isPrimary, isTrue);
  });

  test('alert is null when disabled', () {
    expect(library.alertMessage, isNull);
    expect(mecd.alertMessage, startsWith('<p>Please ensure your booking title'));
  });

  test('tileMessage empty string becomes null', () {
    expect(library.tileMessage, isNull);
    expect(mecd.tileMessage, isNotNull);
  });

  test('RbRuleMessage reads ExceptionMessage', () {
    final message = RbRuleMessage.fromJson({
      'ExceptionMessageKey': 'maximumDaysInAdvance',
      'ExceptionMessage': 'Too far',
      'ExceptionMessageParams': {'days': 28},
    });

    expect(message.key, 'maximumDaysInAdvance');
    expect(message.message, 'Too far');
    expect(message.params['days'], 28);
  });

  test('institution settings expose calendar defaults', () {
    expect(settings.showWeekends, isTrue);
    expect(settings.bookingTimes, 1);
    expect(settings.spanMultipleDays, isFalse);
    expect(settings.weekendDays, [6, 0]);
    expect(settings.maxBookingFormTextLength, 2000);
    expect(settings.calendarDefaults.useCustom, isTrue);
    expect(settings.calendarDefaults.startTime, '08:00');
  });
}
