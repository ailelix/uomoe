import 'booking_type.dart';

class RbInstitutionSettings {
  const RbInstitutionSettings({
    this.timezone = 'Europe/London',
    this.calendarStart = '08:00',
    this.calendarEnd = '21:00',
    this.showWeekends = true,
    this.bookingTimes = 1,
    this.spanMultipleDays = false,
    this.weekendDays = const [6, 0],
    this.maxOccurrences = 50,
    this.maxBookingTitleTextLength = 255,
    this.maxBookingFormTextLength = 2000,
  });

  final String timezone;
  final String calendarStart;
  final String calendarEnd;
  final bool showWeekends;
  final int bookingTimes;
  final bool spanMultipleDays;
  final List<int> weekendDays;
  final int maxOccurrences;
  final int maxBookingTitleTextLength;
  final int maxBookingFormTextLength;

  CalendarOptions get calendarDefaults => CalendarOptions(
        startTime: calendarStart,
        endTime: calendarEnd,
        showWeekends: showWeekends,
        bookingTimes: bookingTimes,
        spanMultipleDays: spanMultipleDays,
        useCustom: true,
      );

  factory RbInstitutionSettings.fromJson(Map<String, Object?> json) {
    final rawWeekendDays = json['WeekendDays'];
    return RbInstitutionSettings(
      timezone: (json['Timezone'] as String?) ??
          (json['TimeZone'] as String?) ??
          'Europe/London',
      calendarStart: (json['CalendarStartTime'] as String?) ??
          (json['CalendarStart'] as String?) ??
          '08:00',
      calendarEnd: (json['CalendarEndTime'] as String?) ??
          (json['CalendarEnd'] as String?) ??
          '21:00',
      showWeekends: (json['CalendarShowWeekends'] as bool?) ?? true,
      bookingTimes: (json['CalendarBookingTimes'] as num?)?.toInt() ?? 1,
      spanMultipleDays: (json['BookingSpanMultipleDays'] as bool?) ?? false,
      weekendDays: rawWeekendDays is List
          ? [
              for (final day in rawWeekendDays)
                if (day is num) day.toInt(),
            ]
          : const [6, 0],
      maxOccurrences: (json['MaxOccurrences'] as num?)?.toInt() ?? 50,
      maxBookingTitleTextLength:
          (json['MaxBookingTitleTextLength'] as num?)?.toInt() ?? 255,
      maxBookingFormTextLength:
          (json['MaxBookingFormTextLength'] as num?)?.toInt() ?? 2000,
    );
  }
}
