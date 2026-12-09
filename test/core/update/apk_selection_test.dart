import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/apk_selection.dart';
import 'package:uomoe/core/update/release_info.dart';

ReleaseAsset _asset(String name) => ReleaseAsset(
  name: name,
  downloadUrl: Uri.parse('https://example.com/$name'),
  size: 100,
);

void main() {
  group('selectApkAsset', () {
    test('picks matching ABI in preference order', () {
      final assets = [
        _asset('uomoe-1.2.0-android-universal.apk'),
        _asset('uomoe-1.2.0-android-armeabi-v7a.apk'),
        _asset('uomoe-1.2.0-android-arm64-v8a.apk'),
      ];

      final picked = selectApkAsset(
        assets,
        version: '1.2.0',
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(picked?.name, 'uomoe-1.2.0-android-arm64-v8a.apk');
    });

    test('falls back to universal apk when no ABI matches', () {
      final assets = [
        _asset('uomoe-1.2.0-android-universal.apk'),
        _asset('uomoe-1.2.0-android-arm64-v8a.apk'),
      ];

      final picked = selectApkAsset(
        assets,
        version: '1.2.0',
        supportedAbis: const ['x86'],
      );
      expect(picked?.name, 'uomoe-1.2.0-android-universal.apk');
    });

    test('returns null when neither ABI nor universal matches', () {
      final assets = [
        _asset('uomoe-1.2.0-android-arm64-v8a.apk'),
        _asset('uomoe-1.1.0-android-universal.apk'),
      ];

      final picked = selectApkAsset(
        assets,
        version: '1.2.0',
        supportedAbis: const ['x86'],
      );
      expect(picked, isNull);
    });

    test('ignores assets with a different version', () {
      final assets = [
        _asset('uomoe-1.1.9-android-arm64-v8a.apk'),
        _asset('uomoe-1.1.9-android-universal.apk'),
      ];

      final picked = selectApkAsset(
        assets,
        version: '1.2.0',
        supportedAbis: const ['arm64-v8a'],
      );
      expect(picked, isNull);
    });
  });

  group('sha256FromSumsFile', () {
    test('parses standard and binary-mode lines and lowercases hex', () {
      const sums = '''
ABCDEF0123  uomoe-1.2.0-android-arm64-v8a.apk
9988776655 *uomoe-1.2.0-android-universal.apk
''';

      expect(
        sha256FromSumsFile(sums, 'uomoe-1.2.0-android-arm64-v8a.apk'),
        'abcdef0123',
      );
      expect(
        sha256FromSumsFile(sums, 'uomoe-1.2.0-android-universal.apk'),
        '9988776655',
      );
      expect(sha256FromSumsFile(sums, 'missing.apk'), isNull);
    });
  });
}
