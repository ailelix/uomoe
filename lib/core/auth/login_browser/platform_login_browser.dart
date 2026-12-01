import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'desktop_login_browser.dart';
import 'inappwebview_login_browser.dart';
import 'login_browser.dart';

/// Selects the appropriate [LoginBrowser] implementation for the current OS.
LoginBrowser createPlatformLoginBrowser({
  required GlobalKey<NavigatorState> navigatorKey,
}) {
  if (Platform.isLinux) {
    return DesktopLoginBrowser();
  }
  return InAppWebViewLoginBrowser(navigatorKey);
}
