import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the video player is in app-level fullscreen.
///
/// [AppShell] watches this to hide the navigation rail / bottom bar while the
/// player fills the window.
class VideoFullscreenNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final videoFullscreenProvider = NotifierProvider<VideoFullscreenNotifier, bool>(
  VideoFullscreenNotifier.new,
);

/// Whether rotating to landscape while playing may automatically enter
/// fullscreen during the current app session.
///
/// Resets to `true` on app launch and stays `false` in memory once the user
/// manually exits fullscreen via the exit button or system back.
class AutoFullscreenAllowedNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void disable() => state = false;
}

final autoFullscreenAllowedProvider =
    NotifierProvider<AutoFullscreenAllowedNotifier, bool>(
      AutoFullscreenAllowedNotifier.new,
    );
