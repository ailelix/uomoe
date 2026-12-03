import 'dart:math' as math;

/// Rotation in whole degrees over `[0, 90)` that turns the dominant wall
/// direction of [polygons] horizontal.
///
/// Every edge votes for its direction (modulo 90°) weighted by its length, so
/// the many short, parallel room walls decide the result rather than an
/// irregular building outline.
double dominantEdgeRotationDegrees(List<List<math.Point<double>>> polygons) {
  final votes = List<double>.filled(90, 0);
  for (final polygon in polygons) {
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length == 0) continue;
      var degrees = math.atan2(dy, dx) * 180 / math.pi % 90;
      if (degrees < 0) degrees += 90;
      votes[degrees.round() % 90] += length;
    }
  }
  var best = 0;
  var bestScore = double.negativeInfinity;
  for (var d = 0; d < 90; d++) {
    // Smooth over neighbouring degrees so a wall at 21.6° and one at 22.4°
    // count together.
    final score =
        votes[(d + 89) % 90] * 0.5 + votes[d] + votes[(d + 1) % 90] * 0.5;
    if (score > bestScore) {
      bestScore = score;
      best = d;
    }
  }
  return ((90 - best) % 90).toDouble();
}

class _ProjectedRoom {
  _ProjectedRoom({required this.properties, required this.points});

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

  // Align to the bookable rooms' walls: a building's wings can sit at
  // different angles, and the rooms people book are what they look at.
  final bookablePolygons = [
    for (final MapEntry(key: floorKey, value: rooms)
        in projectedByFloor.entries)
      for (final room in rooms)
        if (entriesByFloor[floorKey]!.any((e) => _matches(room.properties, e)))
          room.points,
  ];
  final rotation = dominantEdgeRotationDegrees(
    bookablePolygons.isNotEmpty
        ? bookablePolygons
        : [
            for (final rooms in projectedByFloor.values)
              for (final room in rooms) room.points,
          ],
  );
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

  // Turn the floor a quarter so the bookable rooms run horizontally: the map
  // area on a phone (above the timeline sheet) is wider than it is tall.
  var bookMinX = double.infinity;
  var bookMinY = double.infinity;
  var bookMaxX = double.negativeInfinity;
  var bookMaxY = double.negativeInfinity;
  projectedByFloor.forEach((floorKey, rooms) {
    final floorEntries = entriesByFloor[floorKey]!;
    for (final room in rooms) {
      if (!floorEntries.any((e) => _matches(room.properties, e))) continue;
      for (final point in room.points) {
        bookMinX = math.min(bookMinX, point.x);
        bookMaxX = math.max(bookMaxX, point.x);
        bookMinY = math.min(bookMinY, point.y);
        bookMaxY = math.max(bookMaxY, point.y);
      }
    }
  });
  if (bookMaxY - bookMinY > bookMaxX - bookMinX) {
    for (final rooms in projectedByFloor.values) {
      for (final room in rooms) {
        room.points = [
          for (final point in room.points) math.Point(-point.y, point.x),
        ];
      }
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
        if (_matches(properties, entry)) {
          matchedEntry = entry;
          usedRoomIds.add('$floorKey:$roomId');
          break;
        }
      }
      if (matchedEntry != null) usedEntries.add(matchedEntry);

      outputRooms.add({
        'label': matchedEntry == null
            ? null
            : _labelFor(properties, matchedEntry),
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

    // Largest first: building and wing outlines must sit under the rooms
    // they contain, or they would paint over them.
    outputRooms.sort(
      (a, b) =>
          _area((b! as Map)['outline'] as List)
              .compareTo(_area((a! as Map)['outline'] as List)),
    );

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

bool _matches(Map<String, Object?> properties, Map<String, Object?> entry) {
  final match = entry['match'] as String?;
  if (match == null) return false;
  return switch (entry['matchBy']) {
    'namePrefix' => ((properties['name'] as String?) ?? '').startsWith(match),
    'externalId' => properties['externalId'] == match,
    _ => false,
  };
}

String? _labelFor(Map<String, Object?> properties, Map<String, Object?> entry) {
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
        [(point[0] as num).toDouble(), (point[1] as num).toDouble()],
  ];
}

/// Absolute polygon area (shoelace formula) of `[[x, y], …]`.
double _area(List outline) {
  var sum = 0.0;
  for (var i = 0; i < outline.length; i++) {
    final a = outline[i] as List;
    final b = outline[(i + 1) % outline.length] as List;
    sum += (a[0] as num) * (b[1] as num) - (b[0] as num) * (a[1] as num);
  }
  return sum.abs() / 2;
}

double _round2(double value) => double.parse(value.toStringAsFixed(2));

/// Crops every floor of a built [building] to its bookable rooms plus
/// [margin] metres, so the app can show those rooms large.
///
/// The frame is clamped to the original floor. Rooms wholly outside it are
/// dropped; rooms crossing its edge (corridors, halls) are kept whole and the
/// app clips them to the floor box when drawing, so no fake walls appear
/// along the cut.
Map<String, Object?> cropFloors(
  Map<String, Object?> building, {
  double margin = 4,
}) {
  final floors = <Object?>[];
  for (final rawFloor in building['floors']! as List) {
    final floor = (rawFloor! as Map).cast<String, Object?>();
    final rooms = [
      for (final r in floor['rooms']! as List)
        (r! as Map).cast<String, Object?>(),
    ];

    List<List<double>> outlineOf(Map<String, Object?> room) => [
      for (final p in room['outline']! as List)
        [((p! as List)[0] as num).toDouble(), (p[1] as num).toDouble()],
    ];

    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final room in rooms) {
      if (room['rb'] == null) continue;
      for (final p in outlineOf(room)) {
        left = math.min(left, p[0]);
        right = math.max(right, p[0]);
        top = math.min(top, p[1]);
        bottom = math.max(bottom, p[1]);
      }
    }
    if (left == double.infinity) {
      floors.add(floor);
      continue;
    }
    final width = (floor['width'] as num).toDouble();
    final height = (floor['height'] as num).toDouble();
    left = math.max(0, left - margin);
    top = math.max(0, top - margin);
    right = math.min(width, right + margin);
    bottom = math.min(height, bottom + margin);

    final kept = <Object?>[];
    for (final room in rooms) {
      final outline = outlineOf(room);
      final minX = outline.map((p) => p[0]).reduce(math.min);
      final maxX = outline.map((p) => p[0]).reduce(math.max);
      final minY = outline.map((p) => p[1]).reduce(math.min);
      final maxY = outline.map((p) => p[1]).reduce(math.max);
      if (maxX <= left || minX >= right || maxY <= top || minY >= bottom) {
        continue;
      }
      kept.add({
        ...room,
        'outline': [
          for (final p in outline) [_round2(p[0] - left), _round2(p[1] - top)],
        ],
      });
    }
    floors.add({
      ...floor,
      'width': _round2(right - left),
      'height': _round2(bottom - top),
      'rooms': kept,
    });
  }
  return {...building, 'floors': floors};
}
