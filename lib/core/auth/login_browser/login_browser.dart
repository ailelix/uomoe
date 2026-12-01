import '../../common/browser_cookie.dart';

/// Parameters for launching an interactive [LoginBrowser] session.
class LoginBrowserRequest {
  const LoginBrowserRequest({
    required this.initialUrl,
    required this.isDone,
    this.userAgent,
    this.cookieUrls = const [],
    this.completionScript,
    this.title = 'Sign in',
  });

  final Uri initialUrl;
  final String? userAgent;
  final bool Function(Uri url) isDone;
  final List<Uri> cookieUrls;
  final String? completionScript;
  final String title;
}

/// Outcome of a [LoginBrowser.run] invocation.
sealed class LoginBrowserResult {
  const LoginBrowserResult();
}

final class LoginBrowserCompleted extends LoginBrowserResult {
  const LoginBrowserCompleted({
    required this.finalUrl,
    required this.cookies,
    this.scriptResult,
  });

  final Uri finalUrl;
  final List<BrowserCookie> cookies;
  final Object? scriptResult;
}

final class LoginBrowserCancelled extends LoginBrowserResult {
  const LoginBrowserCancelled();
}

/// Platform-agnostic interface for interactive WebView login.
abstract interface class LoginBrowser {
  Future<LoginBrowserResult> run(LoginBrowserRequest request);
}
