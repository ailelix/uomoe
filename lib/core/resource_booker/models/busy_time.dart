enum BusyTimeKind {
  resource,
  template,
  event,
  booking,
  general,
  concurrency,
  pattern,
  exam,
  unknown,
}

class BusyTime {
  const BusyTime({
    required this.kind,
    required this.start,
    required this.durationMinutes,
    this.name,
    this.description,
  });

  final BusyTimeKind kind;
  final DateTime start;
  final int durationMinutes;
  final String? name;
  final String? description;

  DateTime get end => start.add(Duration(minutes: durationMinutes));

  factory BusyTime.fromJson(Map<String, Object?> json) {
    final typeIdx = (json['AvailabilityType'] as num?)?.toInt();
    final kind = (typeIdx != null && typeIdx >= 0 && typeIdx < 8)
        ? BusyTimeKind.values[typeIdx]
        : BusyTimeKind.unknown;

    return BusyTime(
      kind: kind,
      start: DateTime.parse(json['StartDateTime'] as String),
      durationMinutes: (json['Duration'] as num?)?.toInt() ?? 0,
      name: json['Name'] as String?,
      description: json['Description'] as String?,
    );
  }
}
