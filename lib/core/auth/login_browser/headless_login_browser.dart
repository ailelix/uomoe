import '../../common/errors.dart';
import '../../common/service.dart';
import 'login_browser.dart';

/// [LoginBrowser] for background isolates, which have no UI: any attempt at
/// interactive login fails immediately instead of opening a window.
class HeadlessLoginBrowser implements LoginBrowser {
  const HeadlessLoginBrowser(this.service);

  final Service service;

  @override
  Future<LoginBrowserResult> run(LoginBrowserRequest request) =>
      Future.error(NeedsLoginException(service, detail: 'headless'));
}
