import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan.dart';

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.assets);

  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    final value = assets[key];
    if (value == null) {
      throw FlutterError('Asset not found: $key');
    }
    final bytes = Uint8List.fromList(utf8.encode(value));
    return ByteData.view(bytes.buffer);
  }
}

Map<String, Object?> _room({
  String? label,
  String name = 'Room',
  List<List<double>> outline = const [
    [0, 0],
    [1, 0],
    [1, 1],
    [0, 1],
  ],
  Map<String, Object?>? rb,
}) {
  return {'label': label, 'name': name, 'outline': outline, 'rb': rb};
}

void main() {
  test('parses floors and rooms', () {
    final building = FloorPlanBuilding.fromJson({
      'building': 'ENGA',
      'name': 'Engineering A',
      'floors': [
        {
          'key': '10',
          'label': '1',
          'width': 20.5,
          'height': 10.25,
          'rooms': [
            _room(
              label: '1A.007',
              name: '1A.007',
              rb: {
                'resourceId': 'rid',
                'resourceName': 'Nancy Rothwell_1A.007 M&T',
                'bookingTypeId': 'bt',
              },
            ),
            _room(name: 'Corridor'),
          ],
        },
      ],
    });

    expect(building.id, 'ENGA');
    expect(building.name, 'Engineering A');
    final floor = building.floors.single;
    expect(floor.key, '10');
    expect(floor.label, '1');
    expect(floor.size, const Size(20.5, 10.25));
    expect(floor.rooms.length, 2);
    expect(floor.rooms.first.label, '1A.007');
    expect(floor.rooms.first.rb?.resourceId, 'rid');
    expect(floor.rooms.last.rb, isNull);
  });

  test('contains hit-tests inside a polygon', () {
    final room = FloorPlanRoom.fromJson(
      _room(
        outline: const [
          [0, 0],
          [10, 0],
          [0, 10],
        ],
      ),
    );

    expect(room.contains(const Offset(1, 1)), isTrue);
    expect(room.contains(const Offset(9, 9)), isFalse);
    expect(room.bounds, const Rect.fromLTRB(0, 0, 10, 10));
  });

  test('loadFloorPlans skips a broken asset', () async {
    final good = jsonEncode({
      'building': 'MAIN_LIBRARY',
      'name': 'Main Library',
      'floors': <Object?>[],
    });
    final bundle = _FakeBundle({
      kFloorPlanAssets[0]: good,
      kFloorPlanAssets[1]: '{not json',
      // kFloorPlanAssets[2] is missing.
    });

    final plans = await loadFloorPlans(bundle);

    expect(plans.length, 1);
    expect(plans.single.id, 'MAIN_LIBRARY');
  });
}
