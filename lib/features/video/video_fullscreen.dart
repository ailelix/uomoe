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
