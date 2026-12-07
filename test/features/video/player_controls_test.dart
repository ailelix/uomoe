import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/video/player_controls.dart';
import 'package:video_player/video_player.dart';

void main() {
  /// A phone in portrait: the narrowest common width.
  const phone = Size(360, 640);

  Future<int> pumpControls(WidgetTester tester, {Size size = phone}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var fullscreenTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: PlayerControls(
              // A long lecture: the widest time label.
              value: const VideoPlayerValue(
                duration: Duration(hours: 1, minutes: 50),
                position: Duration(hours: 1, minutes: 2, seconds: 3),
                isInitialized: true,
              ),
              visible: true,
              showVolume: false,
              volume: 1,
              speed: 1.25,
              captionsAvailable: true,
              captionsEnabled: false,
              isFullscreen: false,
              onTogglePlay: () {},
              onSeekTo: (_) {},
              onSeekBy: (_) {},
              onVolumeChanged: (_) {},
              onToggleMute: () {},
              onSpeedChanged: (_) {},
              onToggleCaptions: () {},
              onToggleFullscreen: () => fullscreenTaps++,
              onUserInteraction: () {},
              onRestoreFocus: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.fullscreen));
    return fullscreenTaps;
  }

  testWidgets('the fullscreen button fits on a phone in portrait', (
    tester,
  ) async {
    final taps = await pumpControls(tester);

    expect(tester.takeException(), isNull, reason: 'controls row overflowed');
    expect(taps, 1);
  });

  testWidgets('the fullscreen button fits an inline card on a small phone', (
    tester,
  ) async {
    final taps = await pumpControls(tester, size: const Size(320, 640));

    expect(tester.takeException(), isNull, reason: 'controls row overflowed');
    expect(taps, 1);
  });

  testWidgets('a phone still shows the playback time', (tester) async {
    await pumpControls(tester);

    expect(find.text('1:02:03 / 1:50:00'), findsOneWidget);
  });

  testWidgets('wide windows keep the time next to the play button', (
    tester,
  ) async {
    await pumpControls(tester, size: const Size(1000, 640));

    final time = tester.getCenter(find.text('1:02:03 / 1:50:00'));
    final play = tester.getCenter(find.byIcon(Icons.play_arrow));
    expect(time.dy, moreOrLessEquals(play.dy, epsilon: 1));
  });

  testWidgets('a phone keeps the 10 s seek buttons', (tester) async {
    await pumpControls(tester);

    expect(find.byIcon(Icons.replay_10), findsOneWidget);
    expect(find.byIcon(Icons.forward_10), findsOneWidget);
  });
}
