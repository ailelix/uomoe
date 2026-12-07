import 'package:shared_preferences/shared_preferences.dart';

/// Room capacities kept on disk: they almost never change, and fetching them
/// costs one Resource Booker request per room.
class RoomCapacityCache {
  RoomCapacityCache(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const maxAge = Duration(days: 30);
  static const _prefix = 'rb.roomCapacity.';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  /// Null on a miss. A hit may still carry a null capacity: the room has
  /// none listed, which is worth remembering too.
  ({int? capacity})? read(String resourceId) {
    final raw = _prefs.getString('$_prefix$resourceId');
    if (raw == null) return null;
    if (raw.split('|') case [final storedAt, final capacity]) {
      final millis = int.tryParse(storedAt);
      if (millis == null) return null;
      final stored = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
      if (_clock().difference(stored) > maxAge) return null;
      return (capacity: int.tryParse(capacity));
    }
    return null;
  }

  Future<void> write(String resourceId, int? capacity) {
    final storedAt = _clock().millisecondsSinceEpoch;
    return _prefs.setString(
      '$_prefix$resourceId',
      '$storedAt|${capacity ?? ''}',
    );
  }
}
