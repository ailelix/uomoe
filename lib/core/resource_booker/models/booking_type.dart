class ResourceRestrictionRule {
  const ResourceRestrictionRule({
    required this.identity,
    this.name = '',
    this.resourceTypeIdentity,
  });

  final String identity;
  final String name;
  final String? resourceTypeIdentity;

  factory ResourceRestrictionRule.fromJson(Map<String, Object?> json) {
    return ResourceRestrictionRule(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      resourceTypeIdentity: json['ResourceTypeIdentity'] as String?,
    );
  }
}

class CalendarOptions {
  const CalendarOptions({
    this.startTime,
    this.endTime,
    this.slotDurationMinutes,
    this.minDurationMinutes,
    this.maxDurationMinutes,
  });

  final String? startTime;
  final String? endTime;
  final int? slotDurationMinutes;
  final int? minDurationMinutes;
  final int? maxDurationMinutes;

  factory CalendarOptions.fromJson(Map<String, Object?> json) {
    return CalendarOptions(
      startTime: json['StartTime'] as String?,
      endTime: json['EndTime'] as String?,
      slotDurationMinutes: (json['SlotDuration'] as num?)?.toInt(),
      minDurationMinutes: (json['MinDuration'] as num?)?.toInt(),
      maxDurationMinutes: (json['MaxDuration'] as num?)?.toInt(),
    );
  }
}

class BookingType {
  const BookingType({
    required this.identity,
    required this.name,
    this.description,
    this.infoMessage,
    this.calendarOptions,
    this.resourceRestrictionRules = const [],
  });

  final String identity;
  final String name;
  final String? description;
  final String? infoMessage;
  final CalendarOptions? calendarOptions;
  final List<ResourceRestrictionRule> resourceRestrictionRules;

  factory BookingType.fromJson(Map<String, Object?> json) {
    final rawCal = json['CalendarOptions'];
    final rawRules = json['ResourceRestrictionRules'];
    return BookingType(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
      infoMessage: json['InfoMessage'] as String?,
      calendarOptions: rawCal is Map
          ? CalendarOptions.fromJson(rawCal.cast<String, Object?>())
          : null,
      resourceRestrictionRules: [
        if (rawRules is List)
          for (final r in rawRules)
            if (r is Map)
              ResourceRestrictionRule.fromJson(r.cast<String, Object?>()),
      ],
    );
  }
}
