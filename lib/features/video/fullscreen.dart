import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

/// Whether the current platform uses desktop window fullscreen rather than
/// mobile system UI / orientation APIs.
bool get isDesktopVideoPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows);

/// Whether the current platform is a mobile device (Android or iOS).
bool get isMobileVideoPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Toggles app-level fullscreen for the video player across desktop and mobile.
Future<void> setAppFullscreen(bool on) async {
  if (kIsWeb) return;
  if (isDesktopVideoPlatform) {
    WindowManager.instance.getCurrent()?.isFullScreen = on;
    return;
  }
  if (on) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  } else {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(const []);
  }
}
