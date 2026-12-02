import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A player that can be paused when another inline player starts.
abstract interface class VideoPlaybackSession {
  void pauseForOtherPlayer();
}

/// Ensures at most one inline video is playing at a time.
class VideoPlaybackCoordinator extends Notifier<VideoPlaybackSession?> {
  @override
  VideoPlaybackSession? build() => null;

  /// Makes [session] the active player, pausing the previous one.
  void activate(VideoPlaybackSession session) {
    if (identical(state, session)) return;
    state?.pauseForOtherPlayer();
    state = session;
  }

  /// Clears [session] if it is still the active player.
  void deactivate(VideoPlaybackSession session) {
    if (identical(state, session)) state = null;
  }
}

final videoPlaybackCoordinatorProvider =
    NotifierProvider<VideoPlaybackCoordinator, VideoPlaybackSession?>(
      VideoPlaybackCoordinator.new,
    );
