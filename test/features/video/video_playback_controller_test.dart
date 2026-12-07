import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/video/video_playback_controller.dart';
import 'package:uomoe/features/video/video_prefs.dart';
import 'package:uomoe/features/video/video_source.dart';
import 'package:flutter/widgets.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _MockLectureApi extends Mock implements LectureVideoApi {}

class _MockStudioApi extends Mock implements CanvasStudioApi {}

class _MockFilesApi extends Mock implements FilesApi {}

/// Platform that initializes a 120-second video. With [failSeek] seeking
/// fails, exercising the post-initialize failure path before the controller is
/// owned by [VideoPlaybackController].
class _FakeVideoPlatform extends VideoPlayerPlatform {
  bool failSeek = true;
  final disposed = <int>[];
  final played = <int>[];
  final _events = <int, StreamController<VideoEvent>>{};
  int _nextId = 1;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _nextId++;
    late final StreamController<VideoEvent> events;
    events = StreamController<VideoEvent>(
      onListen: () {
        scheduleMicrotask(() {
          events
            ..add(
              VideoEvent(
                eventType: VideoEventType.isPlayingStateUpdate,
                isPlaying: false,
              ),
            )
            ..add(
              VideoEvent(
                eventType: VideoEventType.initialized,
                duration: const Duration(seconds: 120),
                size: const Size(16, 9),
              ),
            );
        });
      },
    );
    _events[id] = events;
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool prevent,
  ) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> play(int playerId) async {
    played.add(playerId);
  }

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    if (failSeek) throw StateError('seekTo failed');
  }

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> dispose(int playerId) async {
    disposed.add(playerId);
    await _events.remove(playerId)?.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeVideoPlatform platform;
  late VideoPlayerPlatform originalPlatform;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('video_controller_test_');
    originalPlatform = VideoPlayerPlatform.instance;
    platform = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
  });

  tearDown(() async {
    VideoPlayerPlatform.instance = originalPlatform;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('a failure after initialize disposes the pending controller', () async {
    final downloads = VideoDownloadStore(Directory('${tempDir.path}/videos'));
    await downloads.save(
      'lecture-local',
      'Local video',
      (target) => target.writeAsBytes([0, 1, 2]),
    );
    final prefs = VideoPrefs(await SharedPreferences.getInstance());
    await prefs.saveProgress(
      'local',
      const Duration(seconds: 30),
      const Duration(seconds: 120),
    );
    final controller = VideoPlaybackController(
      source: const LectureSource('local'),
      lectureApi: _MockLectureApi(),
      studioApi: _MockStudioApi(),
      filesApi: _MockFilesApi(),
      downloads: downloads,
      prefs: prefs,
    );
    addTearDown(controller.dispose);

    await controller.initialize();

    expect(controller.hasError, isTrue);
    expect(controller.video, isNull);
    expect(platform.disposed, [
      1,
    ], reason: 'the controller created for the failed load must be disposed');
  });

  group('autoplayAfter', () {
    late VideoPlaybackController controller;

    /// Loading reads the downloaded file, which is real I/O: wait for the
    /// result rather than a fixed number of event-loop turns.
    Future<void> untilLoaded() async {
      for (var i = 0; i < 200 && !controller.isInitialized; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(controller.isInitialized, isTrue, reason: 'video never loaded');
    }

    setUp(() async {
      platform.failSeek = false;
      final downloads = VideoDownloadStore(Directory('${tempDir.path}/v'));
      await downloads.save(
        'lecture-local',
        'Local video',
        (target) => target.writeAsBytes([0, 1, 2]),
      );
      controller = VideoPlaybackController(
        source: const LectureSource('local'),
        lectureApi: _MockLectureApi(),
        studioApi: _MockStudioApi(),
        filesApi: _MockFilesApi(),
        downloads: downloads,
        prefs: VideoPrefs(await SharedPreferences.getInstance()),
      );
    });

    test('loads at once but starts playing only when released', () async {
      final entered = Completer<void>();

      final load = controller.initialize(autoplayAfter: entered.future);
      await untilLoaded();

      expect(platform.played, isEmpty);

      entered.complete();
      await load;

      expect(platform.played, [1]);
      controller.dispose();
      await pumpEventQueue();
    });

    test('never plays when disposed while waiting', () async {
      final load = controller.initialize(
        autoplayAfter: Completer<void>().future,
      );
      await untilLoaded();

      controller.dispose();
      await load;
      await pumpEventQueue();

      expect(platform.played, isEmpty);
      expect(platform.disposed, [1]);
    });
  });
}
