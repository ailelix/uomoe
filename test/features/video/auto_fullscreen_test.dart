import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/video/fullscreen.dart';
import 'package:uomoe/features/video/inline_video_player_card.dart';
import 'package:uomoe/features/video/video_fullscreen.dart';
import 'package:uomoe/features/video/video_playback_controller.dart';
import 'package:uomoe/features/video/video_player_page.dart';
import 'package:uomoe/features/video/video_prefs.dart';
import 'package:uomoe/features/video/video_source.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _MockLectureApi extends Mock implements LectureVideoApi {}

class _MockStudioApi extends Mock implements CanvasStudioApi {}

class _MockFilesApi extends Mock implements FilesApi {}

class _MockVideoDownloadStore extends Mock implements VideoDownloadStore {}

class _FakeVideoPlatform extends VideoPlayerPlatform {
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
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();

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
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Future<void> dispose(int playerId) async {
    await _events.remove(playerId)?.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('platform helpers', () {
    testWidgets(
      'isMobileVideoPlatform is true on mobile and false on desktop',
      (tester) async {
        for (final target in [TargetPlatform.android, TargetPlatform.iOS]) {
          debugDefaultTargetPlatformOverride = target;
          expect(isMobileVideoPlatform, isTrue);
          expect(isDesktopVideoPlatform, isFalse);
        }
        for (final target in [
          TargetPlatform.linux,
          TargetPlatform.macOS,
          TargetPlatform.windows,
        ]) {
          debugDefaultTargetPlatformOverride = target;
          expect(isMobileVideoPlatform, isFalse);
          expect(isDesktopVideoPlatform, isTrue);
        }
        debugDefaultTargetPlatformOverride = null;
      },
    );
  });

  group('autoFullscreenAllowedProvider', () {
    test('defaults to true and becomes false on disable', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(autoFullscreenAllowedProvider), isTrue);
      container.read(autoFullscreenAllowedProvider.notifier).disable();
      expect(container.read(autoFullscreenAllowedProvider), isFalse);
    });
  });

  group('VideoPlayerPage auto-fullscreen', () {
    late VideoPlayerPlatform originalPlatform;
    late _MockVideoDownloadStore downloads;
    late _MockLectureApi lectureApi;
    late VideoPrefs prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      originalPlatform = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = _FakeVideoPlatform();
      downloads = _MockVideoDownloadStore();
      when(() => downloads.find(any())).thenAnswer((_) async => null);
      when(() => downloads.list()).thenAnswer((_) async => const []);
      lectureApi = _MockLectureApi();
      when(() => lectureApi.resolve(any())).thenAnswer(
        (_) async => LectureVideo(
          videoId: 'local',
          title: 'Local video',
          streamUrl: Uri.parse('https://example.com/video.mp4'),
        ),
      );
      prefs = VideoPrefs(await SharedPreferences.getInstance());
    });

    tearDown(() async {
      VideoPlayerPlatform.instance = originalPlatform;
    });

    Future<ProviderContainer> pumpPage(
      WidgetTester tester, {
      Size size = const Size(400, 800),
      bool pushOverHome = false,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [
          videoDownloadStoreProvider.overrideWithValue(downloads),
          videoPrefsProvider.overrideWithValue(prefs),
          videoPlaybackControllerFactoryProvider.overrideWithValue(
            (source, {onLockedStudio}) => VideoPlaybackController(
              source: source,
              lectureApi: lectureApi,
              studioApi: _MockStudioApi(),
              filesApi: _MockFilesApi(),
              downloads: downloads,
              prefs: prefs,
              onLockedStudio: onLockedStudio,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      const page = VideoPlayerPage(source: LectureSource('local'));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: pushOverHome
                ? Builder(
                    builder: (context) => Scaffold(
                      body: FilledButton(
                        onPressed: () {
                          Navigator.of(
                            context,
                          ).push(MaterialPageRoute<void>(builder: (_) => page));
                        },
                        child: const Text('Open video'),
                      ),
                    ),
                  )
                : page,
          ),
        ),
      );

      if (pushOverHome) {
        await tester.tap(find.text('Open video'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      // Let async video initialization & autoplay settle.
      await tester.pump();
      await tester.pump();

      return container;
    }

    Future<void> setSize(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      'enters fullscreen on landscape while playing and exits on portrait',
      (tester) async {
        final container = await pumpPage(tester);

        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen), findsOneWidget);

        // Rotate to landscape while playing -> auto enters fullscreen.
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);
        expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);
        expect(container.read(autoFullscreenAllowedProvider), isTrue);

        // Rotate back to portrait -> auto exits fullscreen without disabling.
        await setSize(tester, const Size(400, 800));
        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen), findsOneWidget);
        expect(find.byType(AppBar), findsOneWidget);
        expect(container.read(autoFullscreenAllowedProvider), isTrue);

        // Rotate to landscape again while playing -> auto enters again.
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('does not enter fullscreen on landscape when paused', (
      tester,
    ) async {
      final container = await pumpPage(tester);

      // Pause playback via the pause button.
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump();

      await setSize(tester, const Size(800, 400));
      expect(container.read(videoFullscreenProvider), isFalse);
      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('keeps manual fullscreen when rotating back to portrait', (
      tester,
    ) async {
      final container = await pumpPage(tester);

      // Enter fullscreen manually in portrait.
      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pump();
      expect(container.read(videoFullscreenProvider), isTrue);

      // Rotate to landscape, then back to portrait -> stays fullscreen.
      await setSize(tester, const Size(800, 400));
      expect(container.read(videoFullscreenProvider), isTrue);
      await setSize(tester, const Size(400, 800));
      expect(container.read(videoFullscreenProvider), isTrue);
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets(
      'manual exit via button disables auto-fullscreen for the session',
      (tester) async {
        final container = await pumpPage(tester);

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        // Tap exit fullscreen button.
        await tester.tap(find.byIcon(Icons.fullscreen_exit));
        await tester.pump();

        expect(container.read(videoFullscreenProvider), isFalse);
        expect(container.read(autoFullscreenAllowedProvider), isFalse);

        // Rotate to portrait and back to landscape -> stays non-fullscreen.
        await setSize(tester, const Size(400, 800));
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'system back exits fullscreen without popping page and disables auto-fullscreen',
      (tester) async {
        final container = await pumpPage(tester, pushOverHome: true);

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        // System back exits fullscreen instead of popping VideoPlayerPage.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byType(VideoPlayerPage), findsOneWidget);
        expect(find.text('Open video'), findsNothing);
        expect(container.read(videoFullscreenProvider), isFalse);
        expect(container.read(autoFullscreenAllowedProvider), isFalse);

        // Rotating to landscape again does not re-enter fullscreen.
        await setSize(tester, const Size(400, 800));
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);

        // Pressing back when not fullscreen pops the page.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Open video'), findsOneWidget);
        expect(find.byType(VideoPlayerPage), findsNothing);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets('does not auto-fullscreen on desktop', (tester) async {
      final container = await pumpPage(tester);

      await setSize(tester, const Size(800, 400));
      expect(container.read(videoFullscreenProvider), isFalse);
      expect(find.byType(AppBar), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
  });

  group('InlineVideoPlayerCard auto-fullscreen', () {
    late VideoPlayerPlatform originalPlatform;
    late _MockVideoDownloadStore downloads;
    late _MockLectureApi lectureApi;
    late VideoPrefs prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      originalPlatform = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = _FakeVideoPlatform();
      downloads = _MockVideoDownloadStore();
      when(() => downloads.find(any())).thenAnswer((_) async => null);
      when(() => downloads.list()).thenAnswer((_) async => const []);
      lectureApi = _MockLectureApi();
      when(() => lectureApi.resolve(any())).thenAnswer(
        (_) async => LectureVideo(
          videoId: 'local',
          title: 'Local video',
          streamUrl: Uri.parse('https://example.com/video.mp4'),
        ),
      );
      prefs = VideoPrefs(await SharedPreferences.getInstance());
    });

    tearDown(() async {
      VideoPlayerPlatform.instance = originalPlatform;
    });

    Future<ProviderContainer> pumpCard(
      WidgetTester tester, {
      Size size = const Size(400, 800),
      bool pushOverHome = false,
      bool startPlayback = true,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [
          videoDownloadStoreProvider.overrideWithValue(downloads),
          videoPrefsProvider.overrideWithValue(prefs),
          videoPlaybackControllerFactoryProvider.overrideWithValue(
            (source, {onLockedStudio}) => VideoPlaybackController(
              source: source,
              lectureApi: lectureApi,
              studioApi: _MockStudioApi(),
              filesApi: _MockFilesApi(),
              downloads: downloads,
              prefs: prefs,
              onLockedStudio: onLockedStudio,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final coursePage = Scaffold(
        body: ListView(
          children: const [
            InlineVideoPlayerCard(
              source: LectureSource('local'),
              thumbnail: ColoredBox(color: Colors.black),
              title: 'Inline Lecture',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: pushOverHome
                ? Builder(
                    builder: (context) => Scaffold(
                      body: FilledButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => coursePage),
                          );
                        },
                        child: const Text('Open course'),
                      ),
                    ),
                  )
                : coursePage,
          ),
        ),
      );

      if (pushOverHome) {
        await tester.tap(find.text('Open course'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      if (startPlayback) {
        await tester.tap(find.byType(InlineVideoPlayerCard));
        await tester.pump();
        await tester.pump();
      }

      return container;
    }

    Future<void> setSize(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      'enters fullscreen on landscape while playing and exits on portrait',
      (tester) async {
        final container = await pumpCard(tester);

        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen), findsOneWidget);

        // Rotate to landscape while playing -> auto enters overlay fullscreen.
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);
        expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
        expect(container.read(autoFullscreenAllowedProvider), isTrue);

        // Rotate back to portrait -> auto exits without disabling.
        await setSize(tester, const Size(400, 800));
        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen), findsOneWidget);
        expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
        expect(container.read(autoFullscreenAllowedProvider), isTrue);

        // Rotate to landscape again -> auto enters again.
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets(
      'does not enter fullscreen on landscape when unstarted or paused',
      (tester) async {
        final container = await pumpCard(tester, startPlayback: false);

        // Unstarted thumbnail card does not trigger.
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);

        // Start playback in portrait, then pause before rotating.
        await setSize(tester, const Size(400, 800));
        await tester.tap(find.byType(InlineVideoPlayerCard));
        await tester.pump();
        await tester.pump();
        await tester.tap(find.byIcon(Icons.pause));
        await tester.pump();

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets('keeps manual fullscreen when rotating back to portrait', (
      tester,
    ) async {
      final container = await pumpCard(tester);

      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pump();
      expect(container.read(videoFullscreenProvider), isTrue);

      await setSize(tester, const Size(800, 400));
      expect(container.read(videoFullscreenProvider), isTrue);
      await setSize(tester, const Size(400, 800));
      expect(container.read(videoFullscreenProvider), isTrue);
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets(
      'manual exit via button disables auto-fullscreen for the session',
      (tester) async {
        final container = await pumpCard(tester);

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        await tester.tap(find.byIcon(Icons.fullscreen_exit));
        await tester.pump();

        expect(container.read(videoFullscreenProvider), isFalse);
        expect(container.read(autoFullscreenAllowedProvider), isFalse);

        await setSize(tester, const Size(400, 800));
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'system back exits overlay fullscreen without popping course page and disables auto-fullscreen',
      (tester) async {
        final container = await pumpCard(tester, pushOverHome: true);

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        // System back closes the overlay without popping the underlying page.
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(InlineVideoPlayerCard), findsOneWidget);
        expect(find.text('Open course'), findsNothing);
        expect(container.read(videoFullscreenProvider), isFalse);
        expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
        expect(container.read(autoFullscreenAllowedProvider), isFalse);

        // Rotating to landscape again does not re-enter fullscreen.
        await setSize(tester, const Size(400, 800));
        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);

        // Second back press pops the course page cleanly.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Open course'), findsOneWidget);
        expect(find.byType(InlineVideoPlayerCard), findsNothing);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets('does not auto-fullscreen on desktop', (tester) async {
      final container = await pumpCard(tester);

      await setSize(tester, const Size(800, 400));
      expect(container.read(videoFullscreenProvider), isFalse);
      expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets(
      'manual exit in inline card disables auto-fullscreen on VideoPlayerPage in same session',
      (tester) async {
        final container = await pumpCard(tester);

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isTrue);

        await tester.tap(find.byIcon(Icons.fullscreen_exit));
        await tester.pump();
        expect(container.read(autoFullscreenAllowedProvider), isFalse);

        // Navigate to VideoPlayerPage in portrait, then rotate to landscape.
        await setSize(tester, const Size(400, 800));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: VideoPlayerPage(source: LectureSource('local')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await setSize(tester, const Size(800, 400));
        expect(container.read(videoFullscreenProvider), isFalse);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );
  });
}
