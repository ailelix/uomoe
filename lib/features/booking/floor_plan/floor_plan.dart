import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const List<String> kFloorPlanAssets = [
  'assets/floor_plans/MAIN_LIBRARY.json',
  'assets/floor_plans/ENGA.json',
  'assets/floor_plans/ENGB.json',
];

class FloorPlanRbRef {
  const FloorPlanRbRef({
    required this.resourceId,
    required this.resourceName,
    required this.bookingTypeId,
  });

  final String resourceId;
  final String resourceName;
  final String bookingTypeId;

  factory FloorPlanRbRef.fromJson(Map<String, Object?> json) {
    return FloorPlanRbRef(
      resourceId: (json['resourceId'] as String?) ?? '',
      resourceName: (json['resourceName'] as String?) ?? '',
      bookingTypeId: (json['bookingTypeId'] as String?) ?? '',
    );
  }
}

class FloorPlanRoom {
  FloorPlanRoom({
    required this.label,
    required this.name,
    required this.outline,
    this.rb,
  });

  final String? label;
  final String name;
  final List<Offset> outline;
  final FloorPlanRbRef? rb;

  late final Path path = Path()..addPolygon(outline, true);
  late final Rect bounds = path.getBounds();

  bool contains(Offset point) => path.contains(point);

  factory FloorPlanRoom.fromJson(Map<String, Object?> json) {
    final rawOutline = json['outline'];
    final rawRb = json['rb'];
    return FloorPlanRoom(
      label: json['label'] as String?,
      name: (json['name'] as String?) ?? '',
      outline: [
        if (rawOutline is List)
          for (final point in rawOutline)
            if (point is List && point.length >= 2)
              Offset(
                (point[0] as num).toDouble(),
                (point[1] as num).toDouble(),
              ),
      ],
      rb: rawRb is Map
          ? FloorPlanRbRef.fromJson(rawRb.cast<String, Object?>())
          : null,
    );
  }
}

class FloorPlanFloor {
  const FloorPlanFloor({
    required this.key,
    required this.label,
    required this.size,
    required this.rooms,
  });

  final String key;
  final String label;
  final Size size;
  final List<FloorPlanRoom> rooms;

  factory FloorPlanFloor.fromJson(Map<String, Object?> json) {
    final rawRooms = json['rooms'];
    return FloorPlanFloor(
      key: (json['key'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      size: Size(
        ((json['width'] as num?) ?? 0).toDouble(),
        ((json['height'] as num?) ?? 0).toDouble(),
      ),
      rooms: [
        if (rawRooms is List)
          for (final room in rawRooms)
            if (room is Map)
              FloorPlanRoom.fromJson(room.cast<String, Object?>()),
      ],
    );
  }
}

class FloorPlanBuilding {
  const FloorPlanBuilding({
    required this.id,
    required this.name,
    required this.floors,
  });

  final String id;
  final String name;
  final List<FloorPlanFloor> floors;

  factory FloorPlanBuilding.fromJson(Map<String, Object?> json) {
    final rawFloors = json['floors'];
    return FloorPlanBuilding(
      id: (json['building'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      floors: [
        if (rawFloors is List)
          for (final floor in rawFloors)
            if (floor is Map)
              FloorPlanFloor.fromJson(floor.cast<String, Object?>()),
      ],
    );
  }
}

/// Loads every bundled floor plan. A plan that cannot be read or parsed is
/// skipped (the booking UI then falls back to list-only locations).
Future<List<FloorPlanBuilding>> loadFloorPlans(AssetBundle bundle) async {
  final buildings = <FloorPlanBuilding>[];
  for (final asset in kFloorPlanAssets) {
    try {
      final raw = await bundle.loadString(asset);
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Floor plan root is not an object');
      }
      buildings.add(
        FloorPlanBuilding.fromJson(decoded.cast<String, Object?>()),
      );
    } catch (error) {
      debugPrint('Skipping floor plan $asset: $error');
    }
  }
  return buildings;
}
