import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/update_policy.dart';

void main() {
  group('localDateKey', () {
    test('formats yyyy-MM-dd with zero padding', () {
      expect(localDateKey(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('shouldPromptUpdate', () {
    const current = AppSemver(1, 1, 2);
    const newer = AppSemver(1, 2, 0);
    const older = AppSemver(1, 0, 0);
    final today = DateTime(2026, 12, 9, 10, 30);

    test('returns false when autoCheckEnabled is false in auto trigger', () {
      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.auto,
          autoCheckEnabled: false,
          current: current,
          latest: newer,
          skippedVersion: null,
          dismissedDate: null,
          now: today,
        ),
        isFalse,
      );
    });

    test('returns false when latest is equal, older, or null', () {
      for (final latest in [current, older, null]) {
        expect(
          shouldPromptUpdate(
            trigger: UpdateCheckTrigger.auto,
            autoCheckEnabled: true,
            current: current,
            latest: latest,
            skippedVersion: null,
            dismissedDate: null,
            now: today,
          ),
          isFalse,
        );
      }
    });

    test('respects skippedVersion for matching version only', () {
      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.auto,
          autoCheckEnabled: true,
          current: current,
          latest: newer,
          skippedVersion: '1.2.0',
          dismissedDate: null,
          now: today,
        ),
        isFalse,
      );

      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.auto,
          autoCheckEnabled: true,
          current: current,
          latest: newer,
          skippedVersion: '1.1.9',
          dismissedDate: null,
          now: today,
        ),
        isTrue,
      );
    });

    test('respects dismissedDate for today only', () {
      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.auto,
          autoCheckEnabled: true,
          current: current,
          latest: newer,
          skippedVersion: null,
          dismissedDate: '2026-12-09',
          now: today,
        ),
        isFalse,
      );

      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.auto,
          autoCheckEnabled: true,
          current: current,
          latest: newer,
          skippedVersion: null,
          dismissedDate: '2026-12-08',
          now: today,
        ),
        isTrue,
      );
    });

    test('manual trigger ignores autoCheckEnabled, skip, and dismiss', () {
      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.manual,
          autoCheckEnabled: false,
          current: current,
          latest: newer,
          skippedVersion: '1.2.0',
          dismissedDate: '2026-12-09',
          now: today,
        ),
        isTrue,
      );

      expect(
        shouldPromptUpdate(
          trigger: UpdateCheckTrigger.manual,
          autoCheckEnabled: true,
          current: current,
          latest: current,
          skippedVersion: null,
          dismissedDate: null,
          now: today,
        ),
        isFalse,
      );
    });
  });
}
