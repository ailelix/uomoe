class RbInstitutionSettings {
  const RbInstitutionSettings({
    this.timezone = 'Europe/London',
    this.calendarStart = '08:00',
    this.calendarEnd = '21:00',
    this.maxOccurrences = 50,
    this.maxBookingTitleTextLength = 255,
    this.maxBookingFormTextLength = 500,
  });

  final String timezone;
  final String calendarStart;
  final String calendarEnd;
  final int maxOccurrences;
  final int maxBookingTitleTextLength;
  final int maxBookingFormTextLength;

  factory RbInstitutionSettings.fromJson(Map<String, Object?> json) {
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
      maxOccurrences: (json['MaxOccurrences'] as num?)?.toInt() ?? 50,
      maxBookingTitleTextLength:
          (json['MaxBookingTitleTextLength'] as num?)?.toInt() ?? 255,
      maxBookingFormTextLength:
          (json['MaxBookingFormTextLength'] as num?)?.toInt() ?? 500,
    );
  }
}
