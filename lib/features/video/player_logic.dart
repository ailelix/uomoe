import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Orientation;

/// Commands triggered by keyboard shortcuts on the lecture video player page.
enum PlayerCommand {
  togglePlay,
  seekBack,
  seekForward,
  volumeUp,
  volumeDown,
  toggleMute,
  toggleFullscreen,
  exitFullscreen,
  toggleCaptions,
}

const keyboardSeekStep = Duration(seconds: 5);
const buttonSeekStep = Duration(seconds: 10);
const speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

const _resumeMinPosition = Duration(seconds: 10);
const _finishedTailWindow = Duration(seconds: 30);

final _keyMap = <LogicalKeyboardKey, PlayerCommand>{
  LogicalKeyboardKey.space: PlayerCommand.togglePlay,
  LogicalKeyboardKey.arrowLeft: PlayerCommand.seekBack,
  LogicalKeyboardKey.arrowRight: PlayerCommand.seekForward,
  LogicalKeyboardKey.arrowUp: PlayerCommand.volumeUp,
  LogicalKeyboardKey.arrowDown: PlayerCommand.volumeDown,
  LogicalKeyboardKey.keyM: PlayerCommand.toggleMute,
  LogicalKeyboardKey.keyF: PlayerCommand.toggleFullscreen,
  LogicalKeyboardKey.escape: PlayerCommand.exitFullscreen,
  LogicalKeyboardKey.keyC: PlayerCommand.toggleCaptions,
};

/// Maps a pressed [LogicalKeyboardKey] to a [PlayerCommand], or `null` when
/// the key is not bound.
PlayerCommand? commandForKey(LogicalKeyboardKey key) => _keyMap[key];

/// Computes a seek target clamped to `[Duration.zero, duration]`.
Duration seekTarget(Duration position, Duration delta, Duration duration) {
  if (duration <= Duration.zero) return Duration.zero;
  final next = position + delta;
  if (next < Duration.zero) return Duration.zero;
  if (next > duration) return duration;
  return next;
}

/// Adjusts [volume] by [delta], clamped to `[0.0, 1.0]` and rounded to 0.1.
double stepVolume(double volume, double delta) {
  final clamped = (volume + delta).clamp(0.0, 1.0).toDouble();
  return (clamped * 10).round() / 10;
}

/// Returns [saved] if playback should resume there, or `null` to start from 0.
Duration? resumePosition({
  required Duration saved,
  required Duration duration,
}) {
  if (duration <= Duration.zero) return null;
  if (saved > _resumeMinPosition && saved < duration - _finishedTailWindow) {
    return saved;
  }
  return null;
}

/// Whether [position] is close enough to [duration] to treat the recording as
/// finished.
bool isFinished({required Duration position, required Duration duration}) {
  if (duration <= Duration.zero) return false;
  return position >= duration - _finishedTailWindow;
}

/// Whether a playback/resolve failure should trigger one fresh URL resolve.
bool shouldReResolve({required bool alreadyRetried}) => !alreadyRetried;

/// Fullscreen transition requested by [resolveAutoFullscreen].
enum AutoFullscreenAction {
  /// Leave the fullscreen state unchanged.
  none,

  /// Enter fullscreen automatically for landscape playback.
  enter,

  /// Exit an automatically entered fullscreen session upon returning to portrait.
  exit,
}

/// Decides whether a mobile player should automatically enter or exit
/// fullscreen for the given [orientation], playback, and session state.
AutoFullscreenAction resolveAutoFullscreen({
  required bool isMobile,
  required Orientation orientation,
  required bool isPlaying,
  required bool isFullscreen,
  required bool isAutoFullscreen,
  required bool autoFullscreenAllowed,
}) {
  if (!isMobile) return AutoFullscreenAction.none;

  if (!isFullscreen) {
    if (orientation == Orientation.landscape &&
        isPlaying &&
        autoFullscreenAllowed) {
      return AutoFullscreenAction.enter;
    }
    return AutoFullscreenAction.none;
  }

  if (orientation == Orientation.portrait && isAutoFullscreen) {
    return AutoFullscreenAction.exit;
  }
  return AutoFullscreenAction.none;
}
