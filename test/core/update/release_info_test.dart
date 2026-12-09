import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/release_info.dart';

void main() {
  group('ReleaseInfo.fromJson', () {
    test('parses tag, htmlUrl, bodyHtml, and assets with digest', () {
      final json = <String, Object?>{
        'tag_name': 'v1.1.2',
        'html_url': 'https://github.com/ailelix/uomoe/releases/tag/v1.1.2',
        'body_html': '<p>Bug fixes</p>',
        'assets': [
          {
            'name': 'uomoe-1.1.2-android-arm64-v8a.apk',
            'browser_download_url':
                'https://github.com/ailelix/uomoe/releases/download/v1.1.2/uomoe-1.1.2-android-arm64-v8a.apk',
            'size': 12345678,
            'digest': 'sha256:ABCDEF0123456789',
          },
          {
            'name': 'SHA256SUMS.txt',
            'browser_download_url':
                'https://github.com/ailelix/uomoe/releases/download/v1.1.2/SHA256SUMS.txt',
            'size': 256,
          },
        ],
      };

      final info = ReleaseInfo.fromJson(json);

      expect(info.tagName, 'v1.1.2');
      expect(info.version, const AppSemver(1, 1, 2));
      expect(
        info.htmlUrl,
        Uri.parse('https://github.com/ailelix/uomoe/releases/tag/v1.1.2'),
      );
      expect(info.bodyHtml, '<p>Bug fixes</p>');
      expect(info.assets, hasLength(2));
      expect(info.assets[0].name, 'uomoe-1.1.2-android-arm64-v8a.apk');
      expect(
        info.assets[0].downloadUrl,
        Uri.parse(
          'https://github.com/ailelix/uomoe/releases/download/v1.1.2/uomoe-1.1.2-android-arm64-v8a.apk',
        ),
      );
      expect(info.assets[0].size, 12345678);
      expect(info.assets[0].sha256, 'abcdef0123456789');
      expect(info.assets[1].name, 'SHA256SUMS.txt');
      expect(info.assets[1].sha256, isNull);
    });

    test('fromJson tolerates missing body_html', () {
      final info = ReleaseInfo.fromJson({
        'tag_name': 'v1.2.0',
        'html_url': 'https://github.com/ailelix/uomoe/releases/tag/v1.2.0',
        'body_html': null,
        'assets': const <Object?>[],
      });

      expect(info.bodyHtml, '');
    });

    test('sets version to null for pre-release tag', () {
      final info = ReleaseInfo.fromJson({
        'tag_name': 'v2.0.0-rc1',
        'html_url': 'https://github.com/ailelix/uomoe/releases/tag/v2.0.0-rc1',
        'assets': const <Object?>[],
      });

      expect(info.version, isNull);
    });
  });
}
