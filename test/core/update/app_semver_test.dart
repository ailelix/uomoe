import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/app_semver.dart';

void main() {
  group('AppSemver', () {
    test('parses valid versions with optional leading v and build suffix', () {
      expect(AppSemver.tryParse('1.2.3'), const AppSemver(1, 2, 3));
      expect(AppSemver.tryParse('v1.2.3'), const AppSemver(1, 2, 3));
      expect(AppSemver.tryParse('1.2.3+4'), const AppSemver(1, 2, 3));
      expect(
        AppSemver.tryParse('1.1.2+4'),
        equals(AppSemver.tryParse('v1.1.2')),
      );
      expect(AppSemver.tryParse('v1.2.3').toString(), '1.2.3');
    });

    test('returns null for pre-release or invalid versions', () {
      expect(AppSemver.tryParse('1.2.3-beta'), isNull);
      expect(AppSemver.tryParse('v2.0.0-rc1'), isNull);
      expect(AppSemver.tryParse('1.2'), isNull);
      expect(AppSemver.tryParse('abc'), isNull);
      expect(AppSemver.tryParse(''), isNull);
    });

    test('compares major, minor, and patch numerically', () {
      expect(
        AppSemver.tryParse('1.10.0')! > AppSemver.tryParse('1.9.9')!,
        isTrue,
      );
      expect(
        AppSemver.tryParse('2.0.0')! > AppSemver.tryParse('1.99.99')!,
        isTrue,
      );
      expect(
        AppSemver.tryParse('1.2.3')! < AppSemver.tryParse('1.2.4')!,
        isTrue,
      );
      expect(
        AppSemver.tryParse('1.2.3')! > AppSemver.tryParse('1.2.3')!,
        isFalse,
      );
      expect(
        AppSemver.tryParse('1.2.3')! < AppSemver.tryParse('1.2.3')!,
        isFalse,
      );
    });
  });
}
