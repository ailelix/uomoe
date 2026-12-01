import 'package:uomoe/core/auth/login_browser/login_browser.dart';

/// Scripted [LoginBrowser] fake for offline authentication tests.
class FakeLoginBrowser implements LoginBrowser {
  FakeLoginBrowser({
    this.result = const LoginBrowserCancelled(),
    this.onRun,
  });

  LoginBrowserResult result;
  final LoginBrowserResult Function(LoginBrowserRequest request)? onRun;
  final List<LoginBrowserRequest> requests = [];

  @override
  Future<LoginBrowserResult> run(LoginBrowserRequest request) async {
    requests.add(request);
    final handler = onRun;
    if (handler != null) return handler(request);
    return result;
  }
}
