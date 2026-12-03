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
  test('rotation of an axis-aligned rectangle is 0', () {
    final polygon = [
      const math.Point(0.0, 0.0),
      const math.Point(10.0, 0.0),
      const math.Point(10.0, 4.0),
      const math.Point(0.0, 4.0),
    ];
    expect(bestRotationDegrees([polygon]), 0);
  });

  test('rotation of a 30-degree rectangle is 60 or 30 and minimises area', () {
    const angle = 30 * math.pi / 180;
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);
    final polygon = [
      for (final point in const [
        math.Point(0.0, 0.0),
        math.Point(10.0, 0.0),
        math.Point(10.0, 4.0),
        math.Point(0.0, 4.0),
      ])
        math.Point(
          point.x * cosA - point.y * sinA,
          point.x * sinA + point.y * cosA,
        ),
    ];

    final degrees = bestRotationDegrees([polygon]);
    expect(degrees == 30 || degrees == 60, isTrue);

    final radians = degrees * math.pi / 180;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final point in polygon) {
      final x = point.x * math.cos(radians) - point.y * math.sin(radians);
      final y = point.x * math.sin(radians) + point.y * math.cos(radians);
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    expect((maxX - minX) * (maxY - minY), closeTo(40, 0.4));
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
}
