import 'package:uomoe/core/uomoe_core.dart';

import 'floor_plan/floor_plan.dart';

class MappedRoom {
  const MappedRoom({required this.room, required this.resource});

  final FloorPlanRoom room;
  final RbResource resource;
}

class MappedFloor {
  const MappedFloor({required this.floor, required this.rooms});

  final FloorPlanFloor floor;
  final List<MappedRoom> rooms;
}

sealed class BookingLocation {
  const BookingLocation();

  String get title;

  List<RbResource> get resources;
}

final class MapLocation extends BookingLocation {
  const MapLocation({required this.building, required this.floors});

  final FloorPlanBuilding building;
  final List<MappedFloor> floors;

  @override
  String get title => building.name;

  @override
  List<RbResource> get resources => [
    for (final floor in floors)
      for (final room in floor.rooms) room.resource,
  ];
}

final class ListLocation extends BookingLocation {
  const ListLocation({required this.title, required this.resources});

  @override
  final String title;

  @override
  final List<RbResource> resources;
}

/// Builds the location options for one Booking Type (design §5.5, §6.3).
List<BookingLocation> buildLocations({
  required String bookingTypeId,
  required List<RbResource> resources,
  required List<RbResourceGroup> groups,
  required List<FloorPlanBuilding> plans,
}) {
  final matchedResources = <String>{};
  final mappedBuildings = <MapLocation>[];

  for (final building in plans) {
    final floors = <MappedFloor>[];
    final consumedRooms = <FloorPlanRoom>{};

    for (final floor in building.floors) {
      final rooms = <MappedRoom>[];
      for (final room in floor.rooms) {
        final rb = room.rb;
        if (rb == null || rb.bookingTypeId != bookingTypeId) continue;
        if (consumedRooms.contains(room)) continue;

        RbResource? matched;
        for (final resource in resources) {
          if (matchedResources.contains(resource.identity)) continue;
          if (rb.resourceId == resource.identity) {
            matched = resource;
            break;
          }
        }
        if (matched == null) {
          for (final resource in resources) {
            if (matchedResources.contains(resource.identity)) continue;
            if (rb.resourceName == resource.name) {
              matched = resource;
              break;
            }
          }
        }
        if (matched == null) continue;

        consumedRooms.add(room);
        matchedResources.add(matched.identity);
        rooms.add(MappedRoom(room: room, resource: matched));
      }
      if (rooms.isEmpty) continue;
      rooms.sort((a, b) => a.resource.name.compareTo(b.resource.name));
      floors.add(MappedFloor(floor: floor, rooms: rooms));
    }

    if (floors.isEmpty) continue;
    floors.sort((a, b) {
      final aKey = int.tryParse(a.floor.key) ?? 0;
      final bKey = int.tryParse(b.floor.key) ?? 0;
      return bKey.compareTo(aKey);
    });
    mappedBuildings.add(MapLocation(building: building, floors: floors));
  }

  mappedBuildings.sort((a, b) => a.building.name.compareTo(b.building.name));

  final unmatched = [
    for (final resource in resources)
      if (!matchedResources.contains(resource.identity)) resource,
  ]..sort((a, b) => a.name.compareTo(b.name));

  final listLocations = <ListLocation>[];
  final assigned = <String>{};
  for (final group in groups) {
    final members = [
      for (final resource in unmatched)
        if (!assigned.contains(resource.identity) &&
            group.resourceIds.contains(resource.identity))
          resource,
    ];
    if (members.isEmpty) continue;
    for (final resource in members) {
      assigned.add(resource.identity);
    }
    listLocations.add(ListLocation(title: group.name, resources: members));
  }

  final remaining = [
    for (final resource in unmatched)
      if (!assigned.contains(resource.identity)) resource,
  ];
  if (remaining.isNotEmpty) {
    listLocations.add(ListLocation(title: '', resources: remaining));
  }

  return [...mappedBuildings, ...listLocations];
}

/// Floor to show when a building is first opened: floor 1 if it has one,
/// otherwise the lowest floor. [MapLocation.floors] is listed top-down.
int defaultFloorIndex(MapLocation location) {
  final floors = location.floors;
  final first = floors.indexWhere((f) => f.floor.label.trim() == '1');
  if (first >= 0) return first;
  return floors.isEmpty ? 0 : floors.length - 1;
}
