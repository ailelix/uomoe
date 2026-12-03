import 'dart:math' as math;

/// Smallest axis-aligned bounding-box area obtained by rotating [polygons]
/// in one-degree steps over `[0, 90)`.
double bestRotationDegrees(List<List<math.Point<double>>> polygons) {
  var bestDegrees = 0.0;
  var bestArea = double.infinity;
  for (var degrees = 0; degrees < 90; degrees++) {
    final radians = degrees * math.pi / 180;
    final cosA = math.cos(radians);
    final sinA = math.sin(radians);
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final polygon in polygons) {
      for (final point in polygon) {
        final x = point.x * cosA - point.y * sinA;
        final y = point.x * sinA + point.y * cosA;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    final area = (maxX - minX) * (maxY - minY);
    if (area < bestArea - 1e-9) {
      bestArea = area;
      bestDegrees = degrees.toDouble();
    }
  }
  return bestDegrees;
}

class _ProjectedRoom {
  _ProjectedRoom({
    required this.properties,
    required this.points,
  });

  final Map<String, Object?> properties;
  List<math.Point<double>> points;
}

/// Builds a floor plan JSON document for one MapsIndoors building.
///
/// [mapping] is the full `rooms` array from `mapping.json`. Only mapping
/// entries for [building] select floors; every polygon on those floors is
/// emitted (rooms without a Resource Booker reference become background).
Map<String, Object?> buildBuilding({
  required String building,
  required String displayName,
  required List<Map<String, Object?>> locations,
  required List<Map<String, Object?>> mapping,
  String? source,
  void Function(String)? onWarning,
}) {
  final entries = [
    for (final entry in mapping)
      if (entry['building'] == building) entry,
  ];

  final entriesByFloor = <String, List<Map<String, Object?>>>{};
  for (final entry in entries) {
    final floor = entry['floor'] as String?;
    if (floor == null) continue;
    entriesByFloor.putIfAbsent(floor, () => []).add(entry);
  }

  if (entriesByFloor.isEmpty) {
    return {
      'building': building,
      'name': displayName,
      'source': source ?? 'MapsIndoors',
      'floors': <Object?>[],
    };
  }

  final roomsByFloor = <String, List<Map<String, Object?>>>{};
  for (final location in locations) {
    final properties = _properties(location);
    if (properties['building'] != building) continue;
    final floor = properties['floor'] as String?;
    if (floor == null || !entriesByFloor.containsKey(floor)) continue;
    final geometry = location['geometry'];
    if (geometry is! Map || geometry['type'] != 'Polygon') continue;
    if (_outline(geometry).length < 3) continue;
    roomsByFloor.putIfAbsent(floor, () => []).add(location);
  }

  final projectedByFloor = <String, List<_ProjectedRoom>>{};
  for (final floor in entriesByFloor.keys) {
    final rooms = roomsByFloor[floor] ?? const [];
    if (rooms.isEmpty) continue;

    var latSum = 0.0;
    var pointCount = 0;
    for (final room in rooms) {
      final geometry = room['geometry']! as Map;
      for (final point in _outline(geometry)) {
        latSum += point[1];
        pointCount++;
      }
    }
    final lat0 = latSum / pointCount;
    final lonScale = 111320 * math.cos(lat0 * math.pi / 180);

    projectedByFloor[floor] = [
      for (final room in rooms)
        _ProjectedRoom(
          properties: _properties(room),
          points: [
            for (final point in _outline(room['geometry']! as Map))
              math.Point(point[0] * lonScale, -point[1] * 110540),
          ],
        ),
    ];
  }

  final rotation = bestRotationDegrees([
    for (final rooms in projectedByFloor.values)
      for (final room in rooms) room.points,
  ]);
  final radians = rotation * math.pi / 180;
  final cosA = math.cos(radians);
  final sinA = math.sin(radians);

  for (final rooms in projectedByFloor.values) {
    for (final room in rooms) {
      room.points = [
        for (final point in room.points)
          math.Point(
            point.x * cosA - point.y * sinA,
            point.x * sinA + point.y * cosA,
          ),
      ];
    }
  }

  final usedRoomIds = <String>{};
  final usedEntries = <Map<String, Object?>>{};
  final floors = <Object?>[];
  final floorKeys = entriesByFloor.keys.toList()
    ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));

  for (final floorKey in floorKeys) {
    final rooms = projectedByFloor[floorKey];
    if (rooms == null || rooms.isEmpty) continue;
    final floorEntries = entriesByFloor[floorKey]!;

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final room in rooms) {
      for (final point in room.points) {
        if (point.x < minX) minX = point.x;
        if (point.x > maxX) maxX = point.x;
        if (point.y < minY) minY = point.y;
        if (point.y > maxY) maxY = point.y;
      }
    }

    final outputRooms = <Object?>[];
    for (final room in rooms) {
      final properties = room.properties;
      final externalId = properties['externalId'] as String?;
      final name = (properties['name'] as String?) ?? '';
      Map<String, Object?>? matchedEntry;
      for (final entry in floorEntries) {
        final roomId = externalId ?? name;
        if (usedRoomIds.contains('$floorKey:$roomId')) continue;
        final matchBy = entry['matchBy'];
        final match = entry['match'] as String?;
        final matches = switch (matchBy) {
          'namePrefix' => match != null && name.startsWith(match),
          'externalId' => match != null && externalId == match,
          _ => false,
        };
        if (matches) {
          matchedEntry = entry;
          usedRoomIds.add('$floorKey:$roomId');
          break;
        }
      }
      if (matchedEntry != null) usedEntries.add(matchedEntry);

      outputRooms.add({
        'label': matchedEntry == null ? null : _labelFor(properties, matchedEntry),
        'name': name,
        'outline': [
          for (final point in room.points)
            [_round2(point.x - minX), _round2(point.y - minY)],
        ],
        'rb': matchedEntry == null
            ? null
            : {
                'resourceId': matchedEntry['rbResourceId'],
                'resourceName': matchedEntry['rbName'],
                'bookingTypeId': matchedEntry['rbBookingTypeId'],
              },
      });
    }

    floors.add({
      'key': floorKey,
      'label': (rooms.first.properties['floorName'] as String?) ?? floorKey,
      'width': _round2(maxX - minX),
      'height': _round2(maxY - minY),
      'rooms': outputRooms,
    });
  }

  for (final entry in entries) {
    if (!usedEntries.contains(entry)) {
      onWarning?.call(
        'Mapping entry ${entry['rbName']} (${entry['match']}) was not found '
        'on ${entry['building']} floor ${entry['floor']}.',
      );
    }
  }

  return {
    'building': building,
    'name': displayName,
    'source': source ?? 'MapsIndoors',
    'floors': floors,
  };
}

String? _labelFor(
  Map<String, Object?> properties,
  Map<String, Object?> entry,
) {
  final matchBy = entry['matchBy'];
  final match = entry['match'] as String?;
  if (matchBy == 'namePrefix') {
    final name = (properties['name'] as String?) ?? '';
    final green = RegExp(r'^Green\s+(\d+)').firstMatch(name);
    if (green != null) {
      return 'G${green.group(1)!.padLeft(2, '0')}';
    }
    return match;
  }
  if (matchBy == 'externalId') {
    final externalId = properties['externalId'] as String?;
    if (externalId == 'Red 2.5') return 'AV';
    return externalId ?? match;
  }
  return null;
}

Map<String, Object?> _properties(Map<String, Object?> location) {
  final raw = location['properties'];
  if (raw is Map) return raw.cast<String, Object?>();
  return const {};
}

List<List<double>> _outline(Map<Object?, Object?> geometry) {
  final coordinates = geometry['coordinates'];
  if (coordinates is! List || coordinates.isEmpty) return const [];
  final ring = coordinates.first;
  if (ring is! List) return const [];
  return [
    for (final point in ring)
      if (point is List && point.length >= 2)
        [
          (point[0] as num).toDouble(),
          (point[1] as num).toDouble(),
        ],
  ];
}

double _round2(double value) => double.parse(value.toStringAsFixed(2));
