class AvailabilityFilter {
  const AvailabilityFilter({
    required this.start,
    required this.end,
    this.durationMinutes,
  });

  final DateTime start;
  final DateTime end;
  final int? durationMinutes;

  int get effectiveDurationMinutes =>
      durationMinutes ?? end.difference(start).inMinutes;

  Map<String, Object?> toRequestFields() {
    final s = start.toUtc();
    final e = end.toUtc();
    return {
      'CheckAvailability': true,
      'RangeStartDate': _fmtDate(s),
      'RangeStartTime': _fmtTime(s),
      'RangeEndDate': _fmtDate(e),
      'RangeEndTime': _fmtTime(e),
      'Duration': effectiveDurationMinutes,
    };
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _fmtTime(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class RbResource {
  const RbResource({
    required this.identity,
    required this.name,
    this.description,
  });

  final String identity;
  final String name;
  final String? description;

  factory RbResource.fromJson(Map<String, Object?> json) {
    return RbResource(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
    );
  }
}

class RbProperty {
  const RbProperty({
    required this.name,
    this.displayName,
    this.valueType,
    this.value,
  });

  final String name;
  final String? displayName;
  final String? valueType;
  final Object? value;

  String get label {
    final display = displayName;
    if (display != null && display.isNotEmpty) return display;
    return name;
  }

  factory RbProperty.fromJson(Map<String, Object?> json) {
    return RbProperty(
      name: (json['Name'] as String?) ?? '',
      displayName: json['DisplayName'] as String?,
      valueType: json['ValueType'] as String?,
      value: json['Value'],
    );
  }
}

class RbResourceDetail {
  const RbResourceDetail({
    required this.identity,
    required this.name,
    this.description,
    this.imageUri,
    this.properties = const [],
  });

  final String identity;
  final String name;
  final String? description;
  final String? imageUri;
  final List<RbProperty> properties;

  /// Capacity from the `Capacity` property, or null when absent/non-numeric.
  int? get capacity {
    for (final property in properties) {
      if (property.name.toLowerCase() == 'capacity' ||
          (property.displayName?.toLowerCase() == 'capacity')) {
        final value = property.value;
        if (value is num) return value.round();
        if (value is String) return num.tryParse(value.trim())?.round();
        return null;
      }
    }
    return null;
  }

  factory RbResourceDetail.fromJson(Map<String, Object?> json) {
    final rawProperties = json['Properties'];
    return RbResourceDetail(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
      imageUri: json['ImageUri'] as String?,
      properties: [
        if (rawProperties is List)
          for (final property in rawProperties)
            if (property is Map)
              RbProperty.fromJson(property.cast<String, Object?>()),
      ],
    );
  }
}

class RbResourceGroup {
  const RbResourceGroup({
    required this.identity,
    required this.name,
    this.resourceIds = const [],
  });

  final String identity;
  final String name;
  final List<String> resourceIds;

  factory RbResourceGroup.fromJson(Map<String, Object?> json) {
    final rawResources = json['ResourceIdentities'];
    return RbResourceGroup(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      resourceIds: [
        if (rawResources is List)
          for (final resource in rawResources)
            if (resource is Map && resource['Identity'] is String)
              resource['Identity'] as String,
      ],
    );
  }
}
