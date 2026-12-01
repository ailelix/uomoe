import 'dart:async';
import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/login_browser/login_browser.dart';
import 'package:uomoe/core/auth/resource_booker/rb_auth.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/auth/resource_booker/rb_http_login.dart';
import 'package:uomoe/core/auth/resource_booker/rb_token.dart';
import 'package:uomoe/core/common/browser_cookie.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/session_store.dart';

import '../../../support/fake_http_adapter.dart';
import '../../../support/fake_login_browser.dart';
import '../../../support/memory_secure_store.dart';
import 'rb_token_test.dart';

void main() {
  late MemorySecureStore secure;
  late SessionStore sessions;
  late FakeHttpAdapter adapter;
  late Dio configDio;
  late FakeLoginBrowser browser;
  late DateTime now;
  late RbAuth auth;
  var clearedCount = 0;

  void enqueueConfig() {
    final encoded = Uri.encodeComponent(
      jsonEncode({
        'API': {'HOST': 'https://rb-api.example', 'NAMESPACE': 'api'},
      }),
    );
    adapter.enqueue(
      FakeResponse(
        200,
        body:
            '<meta name="scientia-resourcebooker/config/environment" content="$encoded">',
        headers: const {'content-type': ['text/html']},
      ),
    );
    adapter.enqueue(
      const FakeResponse(
        200,
        body:
            '{"ClientId":"Manchester_1","BaseUrl":"https://sciauth-core.scientia.com/issue/oauth","RedirectUrl":"https://resourcebooker.manchester.ac.uk","EntityId":null}',
      ),
    );
  }

  RbAuth makeAuth({
    RbHttpLogin Function(CookieJar jar)? httpLoginFactory,
  }) {
    return RbAuth(
      sessions: sessions,
      browser: browser,
      configApi: RbConfigApi(configDio),
      httpLoginFactory: httpLoginFactory ??
          (jar) => RbHttpLogin(
                dio: Dio(
                  BaseOptions(
                    followRedirects: false,
                    validateStatus: (s) => s != null && s < 500,
                  ),
                )..httpClientAdapter = adapter,
                jar: jar,
                clock: () => now,
              ),
      clearServiceData: () async {
        clearedCount++;
        await sessions.clear(Service.resourceBooker);
      },
      clock: () => now,
    );
  }

  setUp(() {
    clearedCount = 0;
    now = DateTime.utc(2026, 12, 1, 10, 0, 0);
    secure = MemorySecureStore();
    sessions = SessionStore(secure);
    adapter = FakeHttpAdapter();
    configDio = Dio()..httpClientAdapter = adapter;
    browser = FakeLoginBrowser();
    auth = makeAuth();
  });

  test('interactive login with fragment stores token and cookies of target hosts only', () async {
    enqueueConfig();
    final jwt = makeJwt(2000000000);
    browser.result = LoginBrowserCompleted(
      finalUrl: Uri.parse(
        'https://resourcebooker.manchester.ac.uk/#access_token=$jwt&expires_in=7200',
      ),
      cookies: const [
        BrowserCookie(
          name: 'sci',
          value: '1',
          domain: 'sciauth-core.scientia.com',
          path: '/',
          httpOnly: true,
        ),
        BrowserCookie(
          name: 'shib',
          value: '2',
          domain: '.shib.manchester.ac.uk',
          path: '/',
          httpOnly: true,
        ),
        BrowserCookie(
          name: 'other',
          value: '3',
          domain: 'unrelated.example',
          path: '/',
        ),
      ],
    );

    final outcome = await auth.login();
    expect(outcome, LoginOutcome.success);
    expect(auth.state, SessionState.signedIn);

    final storedCookies =
        await sessions.read(Service.resourceBooker, SessionSlots.cookies);
    final list = storedCookies!['items'] as List;
    expect(list, hasLength(2));
  });

  test('interactive login falls back to localStorage scriptResult when fragment absent', () async {
    enqueueConfig();
    final jwt = makeJwt(2000000000);
    browser.result = LoginBrowserCompleted(
      finalUrl: Uri.parse('https://resourcebooker.manchester.ac.uk/'),
      cookies: const [],
      scriptResult: jsonEncode({'access_token': jwt, 'expires_in': 7200}),
    );

    final outcome = await auth.login();
    expect(outcome, LoginOutcome.success);
    expect(auth.state, SessionState.signedIn);
    expect(await auth.accessToken(), jwt);
  });

  test('cancelled interactive login leaves state unchanged and stores nothing', () async {
    enqueueConfig();
    browser.result = const LoginBrowserCancelled();

    final outcome = await auth.login();
    expect(outcome, LoginOutcome.cancelled);
    expect(auth.state, SessionState.signedOut);
    expect(
      await sessions.read(Service.resourceBooker, SessionSlots.token),
      isNull,
    );
  });

  test('accessToken triggers silent refresh 4 minutes before expiry', () async {
    enqueueConfig();
    await sessions.write(
      Service.resourceBooker,
      SessionSlots.token,
      RbToken(
        accessToken: 'expiring_tok',
        expiresAt: now.add(const Duration(minutes: 4)),
      ).toJson(),
    );
    await sessions.write(
      Service.resourceBooker,
      SessionSlots.cookies,
      {
        'items': [
          const BrowserCookie(
            name: 'shib',
            value: 'ok',
            domain: 'shib.manchester.ac.uk',
            path: '/',
            httpOnly: true,
          ).toJson(),
        ],
      },
    );
    await auth.restore();

    final newJwt = makeJwt(2000000000);
    adapter.enqueue(
      FakeResponse(
        302,
        headers: {
          'location': [
            'https://resourcebooker.manchester.ac.uk/#access_token=$newJwt&expires_in=7200',
          ],
        },
      ),
    );

    expect(await auth.accessToken(), newJwt);
    expect(auth.state, SessionState.signedIn);
  });

  test('silent refresh needsInteractive sets state and throws NeedsLoginException', () async {
    enqueueConfig();
    await sessions.write(
      Service.resourceBooker,
      SessionSlots.token,
      RbToken(
        accessToken: 'expiring_tok',
        expiresAt: now.add(const Duration(minutes: 4)),
      ).toJson(),
    );
    await auth.restore();

    adapter.enqueue(
      const FakeResponse(
        200,
        body: '<html><body>unknown</body></html>',
        headers: {'content-type': ['text/html']},
      ),
    );

    await expectLater(
      auth.accessToken(),
      throwsA(
        isA<NeedsLoginException>().having(
          (e) => e.service,
          'service',
          Service.resourceBooker,
        ),
      ),
    );
    expect(auth.state, SessionState.needsInteractiveLogin);
  });

  test('loginWithPassword remembers/forgets credentials and falls back to browser', () async {
    enqueueConfig();
    final jwt = makeJwt(2000000000);
    adapter.enqueue(
      FakeResponse(
        302,
        headers: {
          'location': [
            'https://resourcebooker.manchester.ac.uk/#access_token=$jwt&expires_in=7200',
          ],
        },
      ),
    );

    final ok = await auth.loginWithPassword(
      const RbCredentials(username: 'u', password: 'p'),
      remember: true,
    );
    expect(ok, LoginOutcome.success);
    expect(await auth.remembersPassword, isTrue);

    await auth.forgetPassword();
    expect(await auth.remembersPassword, isFalse);

    // Fallback to interactive browser when HTTP login sees unknown page (e.g. Duo).
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '<div id="duo_iframe"></div>',
        headers: {'content-type': ['text/html']},
      ),
    );
    browser.result = LoginBrowserCompleted(
      finalUrl: Uri.parse(
        'https://resourcebooker.manchester.ac.uk/#access_token=$jwt&expires_in=7200',
      ),
      cookies: const [],
    );

    final fallback = await auth.loginWithPassword(
      const RbCredentials(username: 'u', password: 'p'),
      remember: false,
    );
    expect(fallback, LoginOutcome.success);
    expect(browser.requests, hasLength(1));
    expect(await auth.remembersPassword, isFalse);
  });

  test('logout during pending silent refresh discards result and keeps signedOut', () async {
    enqueueConfig();
    await sessions.write(
      Service.resourceBooker,
      SessionSlots.token,
      RbToken(
        accessToken: 'old_tok',
        expiresAt: now.add(const Duration(minutes: 4)),
      ).toJson(),
    );

    final gate = Completer<void>();
    auth = makeAuth(
      httpLoginFactory: (jar) => _DelayedRbHttpLogin(
        dio: Dio(),
        jar: jar,
        gate: gate.future,
        token: RbToken(
          accessToken: 'late_tok',
          expiresAt: now.add(const Duration(hours: 2)),
        ),
      ),
    );
    await auth.restore();

    final accessFuture = auth.accessToken();
    await pumpEventQueue();

    await auth.logout();
    expect(clearedCount, 1);
    expect(auth.state, SessionState.signedOut);

    gate.complete();
    await expectLater(accessFuture, throwsA(isA<NeedsLoginException>()));

    expect(auth.state, SessionState.signedOut);
    expect(
      await sessions.read(Service.resourceBooker, SessionSlots.token),
      isNull,
    );
  });
}

class _DelayedRbHttpLogin extends RbHttpLogin {
  _DelayedRbHttpLogin({
    required super.dio,
    required super.jar,
    required this.gate,
    required this.token,
  });

  final Future<void> gate;
  final RbToken token;

  @override
  Future<RbHttpLoginResult> run(
    RbConfig config, {
    RbCredentials? credentials,
  }) async {
    await gate;
    return RbHttpLoginSuccess(token);
  }
}
