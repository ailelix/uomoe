import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/video/video_playback_coordinator.dart';

class _FakeSession implements VideoPlaybackSession {
  int pauseCount = 0;

  @override
  void pauseForOtherPlayer() {
    pauseCount++;
  }
}

void main() {
  group('VideoPlaybackCoordinator', () {
    late ProviderContainer container;
    late VideoPlaybackCoordinator coordinator;

    setUp(() {
      container = ProviderContainer();
      coordinator = container.read(videoPlaybackCoordinatorProvider.notifier);
    });

    tearDown(() => container.dispose());

    test('activating a player pauses the previous active player', () {
      final first = _FakeSession();
      final second = _FakeSession();

      coordinator.activate(first);
      expect(container.read(videoPlaybackCoordinatorProvider), same(first));
      expect(first.pauseCount, 0);

      coordinator.activate(second);
      expect(container.read(videoPlaybackCoordinatorProvider), same(second));
      expect(first.pauseCount, 1);
      expect(second.pauseCount, 0);
    });

    test('re-activating the same player does not pause it', () {
      final first = _FakeSession();
      coordinator.activate(first);
      coordinator.activate(first);

      expect(first.pauseCount, 0);
    });

    test('deactivating only clears the matching active player', () {
      final first = _FakeSession();
      final second = _FakeSession();
      coordinator.activate(first);
      coordinator.activate(second);

      coordinator.deactivate(first);
      expect(container.read(videoPlaybackCoordinatorProvider), same(second));

      coordinator.deactivate(second);
      expect(container.read(videoPlaybackCoordinatorProvider), isNull);
    });
  });
}
