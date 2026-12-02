import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A player that can be paused when another inline player starts.
abstract interface class VideoPlaybackSession {
  void pauseForOtherPlayer();
}

/// Ensures at most one inline video is playing at a time.
///
/// A plain mutable object rather than a `Notifier`: players deactivate from
/// `State.dispose`, where Riverpod forbids modifying provider state, and no
/// widget needs to rebuild when the active player changes.
class VideoPlaybackCoordinator {
  VideoPlaybackSession? _active;

  /// The currently active player, if any.
  VideoPlaybackSession? get active => _active;

  /// Makes [session] the active player, pausing the previous one.
  void activate(VideoPlaybackSession session) {
    if (identical(_active, session)) return;
    _active?.pauseForOtherPlayer();
    _active = session;
  }

  /// Clears [session] if it is still the active player.
  void deactivate(VideoPlaybackSession session) {
    if (identical(_active, session)) _active = null;
  }
}

final videoPlaybackCoordinatorProvider = Provider<VideoPlaybackCoordinator>(
  (ref) => VideoPlaybackCoordinator(),
);
