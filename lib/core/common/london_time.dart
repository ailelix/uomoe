/// Returns `+01:00` during UK BST (last Sunday of March 01:00 UTC to last
/// Sunday of October 01:00 UTC) and `+00:00` otherwise.
String europeLondonOffsetAt(DateTime dt) {
  final utc = dt.toUtc();
  final year = utc.year;
  final bstStart = _lastSundayOfMonthUtc(year, DateTime.march, hour: 1);
  final bstEnd = _lastSundayOfMonthUtc(year, DateTime.october, hour: 1);
  final inBst = !utc.isBefore(bstStart) && utc.isBefore(bstEnd);
  return inBst ? '+01:00' : '+00:00';
}

/// London UTC offset in minutes at [instant].
int _offsetMinutesAt(DateTime instant) =>
    europeLondonOffsetAt(instant) == '+01:00' ? 60 : 0;

/// Converts [instant] to a UTC [DateTime] whose fields are the London wall
/// clock reading at that instant.
DateTime toLondonWallClock(DateTime instant) {
  final utc = instant.toUtc();
  return utc.add(Duration(minutes: _offsetMinutesAt(utc)));
}

/// Converts a London wall-clock date and time to the corresponding UTC
/// instant.
///
/// On the BST start day the nonexistent 01:xx is interpreted with `+01:00`.
DateTime londonToInstant(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
]) {
  final wallAsUtc = DateTime.utc(year, month, day, hour, minute);
  final firstOffset = _offsetMinutesAt(wallAsUtc);
  final candidate = wallAsUtc.subtract(Duration(minutes: firstOffset));

  // Prefer the candidate whose own offset agrees with the offset used to build
  // it. For an ambiguous (repeated) wall time either instant is valid; for a
  // nonexistent summer-time gap the first candidate is the `+01:00` reading.
  if (_offsetMinutesAt(candidate) == firstOffset) return candidate;
  final alternative = wallAsUtc.subtract(
    Duration(minutes: _offsetMinutesAt(candidate)),
  );
  if (_offsetMinutesAt(alternative) == _offsetMinutesAt(candidate)) {
    return alternative;
  }
  return candidate;
}

DateTime _lastSundayOfMonthUtc(int year, int month, {required int hour}) {
  final lastDay = DateTime.utc(year, month + 1, 0, hour);
  final daysBack = lastDay.weekday % 7; // Sunday == 7 -> 0
  return lastDay.subtract(Duration(days: daysBack));
}
