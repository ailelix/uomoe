import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/video/player_logic.dart';

void main() {
  group('commandForKey', () {
    test('maps the 9 supported keys to their PlayerCommand', () {
      expect(commandForKey(LogicalKeyboardKey.space), PlayerCommand.togglePlay);
      expect(
        commandForKey(LogicalKeyboardKey.arrowLeft),
        PlayerCommand.seekBack,
      );
      expect(
        commandForKey(LogicalKeyboardKey.arrowRight),
        PlayerCommand.seekForward,
      );
      expect(
        commandForKey(LogicalKeyboardKey.arrowUp),
        PlayerCommand.volumeUp,
      );
      expect(
        commandForKey(LogicalKeyboardKey.arrowDown),
        PlayerCommand.volumeDown,
      );
      expect(commandForKey(LogicalKeyboardKey.keyM), PlayerCommand.toggleMute);
      expect(
        commandForKey(LogicalKeyboardKey.keyF),
        PlayerCommand.toggleFullscreen,
      );
      expect(
        commandForKey(LogicalKeyboardKey.escape),
        PlayerCommand.exitFullscreen,
      );
      expect(
        commandForKey(LogicalKeyboardKey.keyC),
        PlayerCommand.toggleCaptions,
      );
    });

    test('returns null for unsupported keys', () {
      for (final key in const [
        LogicalKeyboardKey.keyK,
        LogicalKeyboardKey.keyJ,
        LogicalKeyboardKey.keyL,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.comma,
        LogicalKeyboardKey.slash,
      ]) {
        expect(commandForKey(key), isNull);
      }
    });
  });

  group('seekTarget', () {
    test('clamps to [0, duration]', () {
      expect(
        seekTarget(
          const Duration(seconds: 3),
          const Duration(seconds: -5),
          const Duration(seconds: 60),
        ),
        Duration.zero,
      );
      expect(
        seekTarget(
          const Duration(seconds: 58),
          const Duration(seconds: 5),
          const Duration(seconds: 60),
        ),
        const Duration(seconds: 60),
      );
      expect(
        seekTarget(
          const Duration(seconds: 20),
          const Duration(seconds: 5),
          const Duration(seconds: 60),
        ),
        const Duration(seconds: 25),
      );
    });
  });

  group('stepVolume', () {
    test('clamps to [0, 1] and rounds to 0.1', () {
      expect(stepVolume(0.95, 0.1), 1.0);
      expect(stepVolume(0.05, -0.1), 0.0);
      expect(stepVolume(0.3, 0.1), 0.4);
      expect(stepVolume(0.7, -0.1), 0.6);
    });
  });

  group('resumePosition & isFinished', () {
    test('resumes only when saved > 10s and < duration - 30s', () {
      expect(
        resumePosition(
          saved: const Duration(seconds: 10),
          duration: const Duration(seconds: 600),
        ),
        isNull,
      );
      expect(
        resumePosition(
          saved: const Duration(seconds: 11),
          duration: const Duration(seconds: 600),
        ),
        const Duration(seconds: 11),
      );
      expect(
        resumePosition(
          saved: const Duration(seconds: 571),
          duration: const Duration(seconds: 600),
        ),
        isNull,
      );
      expect(
        resumePosition(
          saved: const Duration(seconds: 570),
          duration: const Duration(seconds: 600),
        ),
        isNull,
      );
      expect(
        resumePosition(
          saved: const Duration(seconds: 569),
          duration: const Duration(seconds: 600),
        ),
        const Duration(seconds: 569),
      );
    });

    test('isFinished is true within last 30 seconds', () {
      expect(
        isFinished(
          position: const Duration(seconds: 569),
          duration: const Duration(seconds: 600),
        ),
        isFalse,
      );
      expect(
        isFinished(
          position: const Duration(seconds: 570),
          duration: const Duration(seconds: 600),
        ),
        isTrue,
      );
      expect(
        isFinished(position: Duration.zero, duration: Duration.zero),
        isFalse,
      );
    });
  });

  group('shouldReResolve', () {
    test('retries once when not already retried', () {
      expect(shouldReResolve(alreadyRetried: false), isTrue);
      expect(shouldReResolve(alreadyRetried: true), isFalse);
    });
  });
}
