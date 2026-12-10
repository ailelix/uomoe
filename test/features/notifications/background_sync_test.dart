import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/notifications/background_sync.dart';

void main() {
  test('background sync only on Android and iOS', () {
    expect(supportsBackgroundSyncFor(TargetPlatform.android), isTrue);
    expect(supportsBackgroundSyncFor(TargetPlatform.iOS), isTrue);
    for (final p in [
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      expect(supportsBackgroundSyncFor(p), isFalse, reason: p.name);
    }
  });

  test('task id matches the iOS BGTask identifier', () {
    expect(notificationSyncTask, 'uk.felixchen.uomoe.notificationSync');
  });
}
