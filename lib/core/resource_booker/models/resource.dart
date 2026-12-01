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
    this.resourceGroupIdentity,
    this.capacity,
  });

  final String identity;
  final String name;
  final String? description;
  final String? resourceGroupIdentity;
  final int? capacity;

  factory RbResource.fromJson(Map<String, Object?> json) {
    return RbResource(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
      resourceGroupIdentity: json['ResourceGroupIdentity'] as String?,
      capacity: (json['Capacity'] as num?)?.toInt(),
    );
  }
}
