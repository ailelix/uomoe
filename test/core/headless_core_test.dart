import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/login_browser/headless_login_browser.dart';
import 'package:uomoe/core/auth/login_browser/login_browser.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';

void main() {
  test('headless login fails without UI', () async {
    const browser = HeadlessLoginBrowser(Service.canvas);
    await expectLater(
      browser.run(
        LoginBrowserRequest(
          initialUrl: Uri.parse('https://canvas.manchester.ac.uk/login'),
          isDone: (_) => false,
        ),
      ),
      throwsA(
        isA<NeedsLoginException>().having(
          (e) => e.service,
          'service',
          Service.canvas,
        ),
      ),
    );
  });
}
