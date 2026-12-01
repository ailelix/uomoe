import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/shared/window_size.dart';

void main() {
  group('windowClassFor', () {
    test('returns compact for widths below 600', () {
      expect(windowClassFor(0), WindowClass.compact);
      expect(windowClassFor(360), WindowClass.compact);
      expect(windowClassFor(599), WindowClass.compact);
      expect(windowClassFor(599.9), WindowClass.compact);
    });

    test('returns medium for widths from 600 to 839', () {
      expect(windowClassFor(600), WindowClass.medium);
      expect(windowClassFor(720), WindowClass.medium);
      expect(windowClassFor(839), WindowClass.medium);
      expect(windowClassFor(839.9), WindowClass.medium);
    });

    test('returns expanded for widths 840 and above', () {
      expect(windowClassFor(840), WindowClass.expanded);
      expect(windowClassFor(1280), WindowClass.expanded);
    });
  });
}
