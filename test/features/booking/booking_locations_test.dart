import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/booking/booking_locations.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan.dart';

const _bt = 'bt-1';
const _otherBt = 'bt-2';

FloorPlanRoom _mapRoom({
  required String resourceId,
  required String resourceName,
  String bookingTypeId = _bt,
  String name = 'Room',
  String? label,
}) {
  return FloorPlanRoom(
    label: label,
    name: name,
    outline: const [
      Offset(0, 0),
      Offset(1, 0),
      Offset(1, 1),
      Offset(0, 1),
    ],
    rb: FloorPlanRbRef(
      resourceId: resourceId,
      resourceName: resourceName,
      bookingTypeId: bookingTypeId,
    ),
  );
}

FloorPlanFloor _floor(String key, List<FloorPlanRoom> rooms) {
  return FloorPlanFloor(
    key: key,
    label: key,
    size: const Size(10, 10),
    rooms: rooms,
  );
}

FloorPlanBuilding _building(String id, String name, List<FloorPlanFloor> floors) {
  return FloorPlanBuilding(id: id, name: name, floors: floors);
}

RbResource _resource(String id, String name) =>
    RbResource(identity: id, name: name);

RbResourceGroup _group(String name, List<String> ids) =>
    RbResourceGroup(identity: name, name: name, resourceIds: ids);

void main() {
  test('matches by id first then by name', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [
        _resource('r1', 'Resource One'),
        _resource('r2', 'Resource Two'),
      ],
      groups: const [],
      plans: [
        _building('A', 'Building A', [
          _floor('10', [
            _mapRoom(resourceId: 'r1', resourceName: 'Stale Name'),
            _mapRoom(resourceId: 'unknown', resourceName: 'Resource Two'),
          ]),
        ]),
      ],
    );

    final map = locations.single as MapLocation;
    final rooms = map.floors.single.rooms;
    expect(rooms.map((r) => r.resource.identity), ['r1', 'r2']);
  });

  test('unmatched resources go to their RB group', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [
        _resource('r1', 'Mapped'),
        _resource('r3', 'Zeta'),
        _resource('r4', 'Alpha'),
      ],
      groups: [
        _group('Group One', ['r3', 'r4']),
      ],
      plans: [
        _building('A', 'Building A', [
          _floor('10', [_mapRoom(resourceId: 'r1', resourceName: 'Mapped')]),
        ]),
      ],
    );

    expect(locations.length, 2);
    expect(locations.first, isA<MapLocation>());
    final list = locations.last as ListLocation;
    expect(list.title, 'Group One');
    expect(list.resources.map((r) => r.identity), ['r4', 'r3']);
  });

  test('resources with no group go to an untitled list', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [_resource('r5', 'Loose')],
      groups: const [],
      plans: const [],
    );

    final list = locations.single as ListLocation;
    expect(list.title, '');
    expect(list.resources.single.identity, 'r5');
  });

  test('floors without bookable rooms are omitted and floors are top-down', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [
        _resource('r1', 'One'),
        _resource('r2', 'Two'),
      ],
      groups: const [],
      plans: [
        _building('A', 'Building A', [
          _floor('10', []),
          _floor('20', [_mapRoom(resourceId: 'r1', resourceName: 'One')]),
          _floor('30', [_mapRoom(resourceId: 'r2', resourceName: 'Two')]),
        ]),
      ],
    );

    final map = locations.single as MapLocation;
    expect(map.floors.map((f) => f.floor.key), ['30', '20']);
  });

  test('map room whose resource is gone is not a MappedRoom', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [_resource('r1', 'One')],
      groups: const [],
      plans: [
        _building('A', 'Building A', [
          _floor('10', [
            _mapRoom(resourceId: 'removed', resourceName: 'Removed'),
          ]),
        ]),
      ],
    );

    expect(locations.single, isA<ListLocation>());
    final list = locations.single as ListLocation;
    expect(list.resources.single.identity, 'r1');
  });

  test('other booking types plan rooms are ignored', () {
    final locations = buildLocations(
      bookingTypeId: _bt,
      resources: [_resource('r1', 'One')],
      groups: const [],
      plans: [
        _building('A', 'Building A', [
          _floor('10', [
            _mapRoom(
              resourceId: 'r1',
              resourceName: 'One',
              bookingTypeId: _otherBt,
            ),
          ]),
        ]),
      ],
    );

    expect(locations.single, isA<ListLocation>());
  });

  group('defaultFloorIndex', () {
    MapLocation location(List<String> keys) {
      final rooms = <MappedFloor>[
        for (final key in keys)
          MappedFloor(
            floor: FloorPlanFloor(
              key: key,
              label: '${int.parse(key) ~/ 10}',
              size: const Size(10, 10),
              rooms: const [],
            ),
            rooms: const [],
          ),
      ];
      return MapLocation(building: _building('B', 'B', const []), floors: rooms);
    }

    test('opens floor 1 when the building has one', () {
      // Floors are listed top-down: 4, 3, 2, 1.
      expect(defaultFloorIndex(location(['40', '30', '20', '10'])), 3);
    });

    test('otherwise opens the lowest floor', () {
      expect(defaultFloorIndex(location(['40', '30', '20'])), 2);
    });
  });
}
