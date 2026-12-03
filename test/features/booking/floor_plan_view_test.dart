import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Matrix4;
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan_view.dart';

void main() {
  test('fitTransform centers and scales uniformly', () {
    final matrix = fitTransform(
      const Rect.fromLTWH(0, 0, 100, 50),
      const Size(400, 400),
      padding: 0,
    );

    expect(matrix.getMaxScaleOnAxis(), closeTo(4, 1e-9));
    final translation = matrix.getTranslation();
    expect(translation.x, closeTo(0, 1e-9));
    expect(translation.y, closeTo(100, 1e-9));
  });

  test('fitTransform centres content in the part not covered by overlays', () {
    // Bottom 200 px is under the timeline sheet.
    final matrix = fitTransform(
      const Rect.fromLTWH(0, 0, 100, 50),
      const Size(400, 400),
      padding: 0,
      obscured: const EdgeInsets.only(bottom: 200),
    );

    expect(matrix.getMaxScaleOnAxis(), closeTo(4, 1e-9));
    final translation = matrix.getTranslation();
    // Content is 200 px tall at scale 4 and sits exactly in the top 200 px.
    expect(translation.y, closeTo(0, 1e-9));
  });

  group('roomAt', () {
    final room = FloorPlanRoom(
      label: 'A',
      name: 'A',
      outline: const [Offset(10, 10), Offset(12, 10), Offset(12, 12), Offset(10, 12)],
    );
    final view = FloorPlanView(
      floor: FloorPlanFloor(key: '10', label: '1', size: const Size(100, 100), rooms: [room]),
      stateByResourceId: const {},
      selectedResourceId: null,
      resourceIdByRoom: {room: 'r1'},
      onRoomTap: (_) {},
    );
    // 2 screen pixels per metre: the room is a 4 px square at (20, 20).
    final transform = Matrix4.identity()..scaleByDouble(2, 2, 1, 1);

    test('hits a room under the finger', () {
      expect(view.roomAt(const Offset(22, 22), transform), 'r1');
    });

    test('hits a tiny room within the tap tolerance', () {
      expect(view.roomAt(const Offset(32, 22), transform), 'r1');
    });

    test('misses when farther than the tolerance', () {
      expect(view.roomAt(const Offset(50, 22), transform), isNull);
    });
  });

  group('sharedLabelPrefix', () {
    test('drops the floor and wing shared by every room', () {
      expect(sharedLabelPrefix(['1A.007', '1A.040', '1A.044']), '1A.');
    });

    test('keeps labels without a shared dotted prefix', () {
      expect(sharedLabelPrefix(['G01', 'G02', 'G14']), isNull);
      expect(sharedLabelPrefix(['1A.007', '2B.001']), isNull);
    });

    test('a single room keeps its full label', () {
      expect(sharedLabelPrefix(['2B.001']), isNull);
    });
  });
}
