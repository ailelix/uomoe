import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import '../../tool/floor_plans/floor_plan_builder.dart';

Map<String, Object?> _location({
  required String name,
  required List<List<double>> ring,
  String building = 'MAIN_LIBRARY',
  String floor = '10',
  String floorName = '1',
  String? externalId,
}) {
  return {
    'id': '$name-$floor',
    'type': 'Feature',
    'geometry': {
      'type': 'Polygon',
      'coordinates': [ring],
    },
    'properties': {
      'name': name,
      'floor': floor,
      'floorName': floorName,
      'building': building,
      'externalId': externalId,
    },
  };
}

List<List<double>> _rectangle({
  required double lon,
  required double lat,
  double width = 0.0001,
  double height = 0.0001,
}) {
  return [
    [lon, lat],
    [lon + width, lat],
    [lon + width, lat + height],
    [lon, lat + height],
    [lon, lat],
  ];
}

Map<String, Object?> _mappingEntry({
  required String matchBy,
  required String match,
  String building = 'MAIN_LIBRARY',
  String floor = '10',
  String resourceId = 'rb-1',
  String resourceName = 'Room 1',
}) {
  return {
    'rbBookingTypeId': 'bt',
    'rbResourceId': resourceId,
    'rbName': resourceName,
    'solution': 'solution',
    'building': building,
    'floor': floor,
    'matchBy': matchBy,
    'match': match,
  };
}

void main() {
  List<math.Point<double>> rotated(List<math.Point<double>> polygon, double degrees) {
    final a = degrees * math.pi / 180;
    return [
      for (final p in polygon)
        math.Point(p.x * math.cos(a) - p.y * math.sin(a), p.x * math.sin(a) + p.y * math.cos(a)),
    ];
  }

  const rect = [
    math.Point(0.0, 0.0),
    math.Point(10.0, 0.0),
    math.Point(10.0, 4.0),
    math.Point(0.0, 4.0),
  ];

  test('edge alignment of an axis-aligned rectangle is 0', () {
    expect(dominantEdgeRotationDegrees([rect]), 0);
  });

  test('edge alignment undoes a 30-degree tilt', () {
    expect(dominantEdgeRotationDegrees([rotated(rect, 30)]), 60);
  });

  test('many parallel room walls outvote one long diagonal outline', () {
    final rooms = [
      for (var i = 0; i < 6; i++)
        rotated([
          math.Point(i * 5.0, 0.0),
          math.Point(i * 5.0 + 4, 0.0),
          math.Point(i * 5.0 + 4, 4.0),
          math.Point(i * 5.0, 4.0),
        ], 22),
    ];
    final outline = [
      const math.Point(0.0, 0.0),
      const math.Point(40.0, 40.0),
      const math.Point(0.0, 40.0),
    ];
    expect(dominantEdgeRotationDegrees([...rooms, outline]), 68);
  });

  test('bookable rooms end up running horizontally', () {
    // Two bookable rooms stacked north-south plus a wide background hall.
    final result = buildBuilding(
      building: 'ENGA',
      displayName: 'Engineering A',
      locations: [
        _location(name: 'A', building: 'ENGA', externalId: 'A', ring: _rectangle(lon: -2.2, lat: 53.4)),
        _location(name: 'B', building: 'ENGA', externalId: 'B', ring: _rectangle(lon: -2.2, lat: 53.4003)),
        _location(name: 'Hall', building: 'ENGA', ring: _rectangle(lon: -2.2005, lat: 53.4, width: 0.0002)),
      ],
      mapping: [
        _mappingEntry(matchBy: 'externalId', match: 'A', building: 'ENGA'),
        _mappingEntry(matchBy: 'externalId', match: 'B', building: 'ENGA', resourceId: 'rb-2'),
      ],
    );

    final rooms = ((result['floors'] as List).single as Map)['rooms'] as List;
    final booked = [for (final r in rooms.cast<Map>()) if (r['rb'] != null) r];
    final xs = [for (final r in booked) for (final p in (r['outline'] as List).cast<List>()) (p[0] as num).toDouble()];
    final ys = [for (final r in booked) for (final p in (r['outline'] as List).cast<List>()) (p[1] as num).toDouble()];
    final width = xs.reduce(math.max) - xs.reduce(math.min);
    final height = ys.reduce(math.max) - ys.reduce(math.min);
    expect(width, greaterThan(height));
  });

  test('large outlines come first so they never cover rooms', () {
    final result = buildBuilding(
      building: 'ENGA',
      displayName: 'Engineering A',
      locations: [
        _location(name: 'Room', building: 'ENGA', externalId: 'R', ring: _rectangle(lon: -2.2, lat: 53.4)),
        _location(name: 'Building outline', building: 'ENGA', ring: _rectangle(lon: -2.2005, lat: 53.3995, width: 0.002, height: 0.002)),
      ],
      mapping: [_mappingEntry(matchBy: 'externalId', match: 'R', building: 'ENGA')],
    );

    final rooms = ((result['floors'] as List).single as Map)['rooms'] as List;
    expect([for (final r in rooms.cast<Map>()) r['name']], ['Building outline', 'Room']);
  });

  test('maps rb ref by externalId and labels it', () {
    final result = buildBuilding(
      building: 'ENGA',
      displayName: 'Engineering A',
      locations: [
        _location(
          name: '1A.007',
          building: 'ENGA',
          externalId: '1A.007',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'externalId', match: '1A.007', building: 'ENGA'),
      ],
    );

    final room = (result['floors'] as List).single['rooms'].single as Map;
    expect(room['label'], '1A.007');
    expect((room['rb'] as Map)['resourceId'], 'rb-1');
  });

  test('maps Main Library rooms by name prefix', () {
    final result = buildBuilding(
      building: 'MAIN_LIBRARY',
      displayName: 'Main Library',
      locations: [
        _location(
          name: 'Green 04 - Group study room',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'namePrefix', match: 'Green 04 -'),
      ],
    );

    final room = (result['floors'] as List).single['rooms'].single as Map;
    expect(room['label'], 'G04');
    expect((room['rb'] as Map)['resourceName'], 'Room 1');
  });

  test('AV external id maps to the AV label', () {
    final result = buildBuilding(
      building: 'MAIN_LIBRARY',
      displayName: 'Main Library',
      locations: [
        _location(
          name: 'Viewing room',
          externalId: 'Red 2.5',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'externalId', match: 'Red 2.5'),
      ],
    );

    final room = (result['floors'] as List).single['rooms'].single as Map;
    expect(room['label'], 'AV');
  });

  test('background rooms have null rb and label', () {
    final result = buildBuilding(
      building: 'MAIN_LIBRARY',
      displayName: 'Main Library',
      locations: [
        _location(
          name: 'Green 04 - Group study room',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
        _location(
          name: 'Corridor',
          ring: _rectangle(lon: -2.2, lat: 53.4005),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'namePrefix', match: 'Green 04 -'),
      ],
    );

    final rooms = (result['floors'] as List).single['rooms'] as List;
    final background =
        rooms.firstWhere((room) => (room as Map)['name'] == 'Corridor') as Map;
    expect(background['rb'], isNull);
    expect(background['label'], isNull);
  });

  test('origin is top-left and coordinates have 2 decimals', () {
    final result = buildBuilding(
      building: 'MAIN_LIBRARY',
      displayName: 'Main Library',
      locations: [
        _location(
          name: 'Green 04 - Group study room',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'namePrefix', match: 'Green 04 -'),
      ],
    );

    final floor = (result['floors'] as List).single as Map;
    expect(floor['width'], greaterThan(0));
    expect(floor['height'], greaterThan(0));
    final outline = ((floor['rooms'] as List).single as Map)['outline'] as List;
    var hasZeroX = false;
    var hasZeroY = false;
    for (final point in outline) {
      final x = (point as List)[0] as double;
      final y = point[1] as double;
      expect(x, greaterThanOrEqualTo(0));
      expect(y, greaterThanOrEqualTo(0));
      expect((x * 100 - (x * 100).round()).abs(), lessThan(1e-6));
      expect((y * 100 - (y * 100).round()).abs(), lessThan(1e-6));
      if (x == 0) hasZeroX = true;
      if (y == 0) hasZeroY = true;
    }
    expect(hasZeroX, isTrue);
    expect(hasZeroY, isTrue);
  });

  test('mapping entry missing from map is reported', () {
    final warnings = <String>[];
    buildBuilding(
      building: 'MAIN_LIBRARY',
      displayName: 'Main Library',
      locations: [
        _location(
          name: 'Green 04 - Group study room',
          ring: _rectangle(lon: -2.2, lat: 53.4),
        ),
      ],
      mapping: [
        _mappingEntry(matchBy: 'namePrefix', match: 'Green 04 -'),
        _mappingEntry(
          matchBy: 'namePrefix',
          match: 'Green 99 -',
          resourceName: 'Missing room',
        ),
      ],
      onWarning: warnings.add,
    );

    expect(warnings.single, contains('Missing room'));
  });

  group('cropFloors', () {
    Map<String, Object?> room(String name, List<List<double>> outline, {bool bookable = false}) => {
          'label': bookable ? name : null,
          'name': name,
          'outline': outline,
          'rb': bookable ? {'resourceId': name, 'resourceName': name, 'bookingTypeId': 'bt'} : null,
        };
    List<List<double>> box(double l, double t, double r, double b) => [
          [l, t],
          [r, t],
          [r, b],
          [l, b],
        ];
    Map<String, Object?> building(List<Map<String, Object?>> rooms) => {
          'building': 'X',
          'name': 'X',
          'source': 's',
          'floors': [
            {'key': '10', 'label': '1', 'width': 200.0, 'height': 100.0, 'rooms': rooms},
          ],
        };

    test('frames the bookable rooms plus the margin', () {
      final result = cropFloors(
        building([
          room('A', box(50, 40, 54, 46), bookable: true),
          room('B', box(70, 40, 74, 46), bookable: true),
          room('Hall', box(0, 0, 200, 100)),
        ]),
        margin: 3,
      );
      final floor = (result['floors'] as List).single as Map;
      expect(floor['width'], 30.0); // 50-3 … 74+3
      expect(floor['height'], 12.0); // 40-3 … 46+3
      final a = (floor['rooms'] as List).cast<Map>().firstWhere((r) => r['name'] == 'A');
      expect((a['outline'] as List).first, [3.0, 3.0]);
    });

    test('drops rooms wholly outside the frame and keeps ones crossing it', () {
      final result = cropFloors(
        building([
          room('A', box(50, 40, 54, 46), bookable: true),
          room('Far', box(150, 80, 160, 90)),
          room('Corridor', box(0, 44, 200, 48)),
        ]),
        margin: 3,
      );
      final names = [
        for (final r in ((result['floors'] as List).single as Map)['rooms'] as List) (r as Map)['name'],
      ];
      expect(names, containsAll(['A', 'Corridor']));
      expect(names, isNot(contains('Far')));
    });

    test('a frame never reaches past the original floor', () {
      final result = cropFloors(
        building([room('A', box(1, 1, 5, 5), bookable: true)]),
        margin: 3,
      );
      final floor = (result['floors'] as List).single as Map;
      expect(floor['width'], 8.0); // 0 … 5+3
      expect(((floor['rooms'] as List).single as Map)['outline'], [
        [1.0, 1.0],
        [5.0, 1.0],
        [5.0, 5.0],
        [1.0, 5.0],
      ]);
    });
  });
}
