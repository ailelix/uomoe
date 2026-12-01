Map<String, Object?> asJsonMap(Object? raw) {
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map) return raw.cast<String, Object?>();
  throw FormatException('Expected JSON object, got ${raw.runtimeType}');
}

DateTime? parseDate(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toUtc();
}

Uri? parseUri(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return Uri.tryParse(raw);
}

int? parseInt(Object? raw) => raw is num ? raw.toInt() : null;

double? parseDouble(Object? raw) => raw is num ? raw.toDouble() : null;

List<T> parseObjectList<T>(
  Object? raw,
  T Function(Map<String, Object?>) parseItem,
) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map) parseItem(item.cast<String, Object?>()),
  ];
}

List<String> parseStringList(Object? raw) {
  if (raw is! List) return const [];
  return [for (final item in raw) if (item is String) item];
}
