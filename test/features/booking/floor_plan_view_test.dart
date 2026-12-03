import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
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
}
