import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/features/booking/room_capacity_cache.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime.utc(2026, 12, 7);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 12, 7);
  });

  RoomCapacityCache cache() => RoomCapacityCache(prefs, clock: () => now);

  test('unknown room is a miss', () {
    expect(cache().read('rid'), isNull);
  });

  test('remembers a capacity across instances', () async {
    await cache().write('rid', 6);

    expect(cache().read('rid')?.capacity, 6);
  });

  test('remembers that a room has no capacity', () async {
    await cache().write('rid', null);

    final hit = cache().read('rid');
    expect(hit, isNotNull);
    expect(hit!.capacity, isNull);
  });

  test('forgets entries older than maxAge', () async {
    await cache().write('rid', 6);

    now = now.add(RoomCapacityCache.maxAge + const Duration(minutes: 1));

    expect(cache().read('rid'), isNull);
  });

  test('treats a malformed entry as a miss', () async {
    await prefs.setString('rb.roomCapacity.rid', 'garbage');

    expect(cache().read('rid'), isNull);
  });
}
