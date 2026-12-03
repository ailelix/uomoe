import 'institution_settings.dart';

class RbResourceGroupRef {
  const RbResourceGroupRef({required this.identity, required this.name});

  final String identity;
  final String name;

  factory RbResourceGroupRef.fromJson(Map<String, Object?> json) {
    return RbResourceGroupRef(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
    );
  }
}

class ResourceRestrictionRule {
  const ResourceRestrictionRule({
    required this.identity,
    this.name = '',
    this.resourceTypeIdentity,
    this.isPrimary = false,
    this.min = 1,
    this.max = 1,
    this.resourceGroups = const [],
  });

  final String identity;
  final String name;
  final String? resourceTypeIdentity;
  final bool isPrimary;
  final int min;
  final int max;
  final List<RbResourceGroupRef> resourceGroups;

  factory ResourceRestrictionRule.fromJson(Map<String, Object?> json) {
    final rawType = json['ResourceType'];
    final rawGroups = json['ResourceGroups'];
    return ResourceRestrictionRule(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      resourceTypeIdentity: json['ResourceTypeIdentity'] as String? ??
          (rawType is Map ? rawType['Identity'] as String? : null),
      isPrimary: (json['IsPrimary'] as bool?) ?? false,
      min: (json['Min'] as num?)?.toInt() ?? 1,
      max: (json['Max'] as num?)?.toInt() ?? 1,
      resourceGroups: [
        if (rawGroups is List)
          for (final group in rawGroups)
            if (group is Map)
              RbResourceGroupRef.fromJson(group.cast<String, Object?>()),
      ],
    );
  }
}

class CalendarOptions {
  const CalendarOptions({
    this.startTime = '08:00',
    this.endTime = '21:00',
    this.showWeekends = true,
    this.bookingTimes = 1,
    this.spanMultipleDays = false,
    this.useCustom = true,
  });

  final String startTime;
  final String endTime;
  final bool showWeekends;
  final int bookingTimes;
  final bool spanMultipleDays;
  final bool useCustom;

  factory CalendarOptions.fromJson(Map<String, Object?> json) {
    return CalendarOptions(
      startTime: (json['CalendarStartTime'] as String?) ?? '08:00',
      endTime: (json['CalendarEndTime'] as String?) ?? '21:00',
      showWeekends: (json['CalendarShowWeekends'] as bool?) ?? true,
      bookingTimes: (json['CalendarBookingTimes'] as num?)?.toInt() ?? 1,
      spanMultipleDays: (json['BookingSpanMultipleDays'] as bool?) ?? false,
      useCustom: (json['UseCustomCalendarOptions'] as bool?) ?? false,
    );
  }
}

class BookingType {
  const BookingType({
    required this.identity,
    required this.name,
    this.description,
    this.imageUri,
    this.infoMessage,
    this.alertMessage,
    this.tileMessage,
    this.mode = 0,
    this.disabledModeMessage,
    this.bookingFormId,
    this.calendarOptions,
    this.resourceRestrictionRules = const [],
  });

  final String identity;
  final String name;
  final String? description;
  final String? imageUri;
  final String? infoMessage;
  final String? alertMessage;
  final String? tileMessage;
  final int mode;
  final String? disabledModeMessage;
  final String? bookingFormId;
  final CalendarOptions? calendarOptions;
  final List<ResourceRestrictionRule> resourceRestrictionRules;

  ResourceRestrictionRule? get primaryRule {
    for (final rule in resourceRestrictionRules) {
      if (rule.isPrimary) return rule;
    }
    return resourceRestrictionRules.isEmpty ? null : resourceRestrictionRules.first;
  }

  CalendarOptions effectiveCalendar(RbInstitutionSettings settings) {
    final own = calendarOptions;
    if (own != null && own.useCustom) return own;
    return settings.calendarDefaults;
  }

  factory BookingType.fromJson(Map<String, Object?> json) {
    final rawCal = json['CalendarOptions'];
    final rawRules = json['ResourceRestrictionRules'];
    final rawForm = json['BookingForm'];
    return BookingType(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
      imageUri: json['ImageUri'] as String?,
      infoMessage: _enabledMessage(
        json['InfoEnabled'] as bool?,
        json['InfoMessage'] as String?,
      ),
      alertMessage: _enabledMessage(
        json['AlertEnabled'] as bool?,
        json['AlertMessage'] as String?,
      ),
      tileMessage: _nonEmpty(json['TileMessage'] as String?),
      mode: (json['Mode'] as num?)?.toInt() ?? 0,
      disabledModeMessage: _nonEmpty(json['DisabledModeMessage'] as String?),
      bookingFormId: rawForm is Map
          ? rawForm['Identity'] as String?
          : rawForm as String?,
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

  static String? _enabledMessage(bool? enabled, String? message) {
    if (enabled != true) return null;
    return _nonEmpty(message);
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.isEmpty) return null;
    return value;
  }
}
