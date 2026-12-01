import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/canvas/canvas_auth.dart';
import 'package:uomoe/core/auth/canvas/canvas_constants.dart';
import 'package:uomoe/core/auth/canvas/canvas_oauth.dart';
import 'package:uomoe/core/auth/login_browser/login_browser.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/session_store.dart';

import '../../../support/fake_http_adapter.dart';
import '../../../support/fake_login_browser.dart';
import '../../../support/memory_secure_store.dart';

void main() {
  late MemorySecureStore secureStore;
  late SessionStore sessions;
  late FakeHttpAdapter adapter;
  late Dio dio;
  late FakeLoginBrowser browser;
  late CanvasAuth auth;
  var clearedCount = 0;

  setUp(() {
    clearedCount = 0;
    secureStore = MemorySecureStore();
    sessions = SessionStore(secureStore);
    adapter = FakeHttpAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    browser = FakeLoginBrowser();
    auth = CanvasAuth(
      sessions: sessions,
      browser: browser,
      oauth: CanvasOAuthApi(dio),
      clearServiceData: () async {
        clearedCount++;
        await sessions.clear(Service.canvas);
      },
    );
  });

  Future<void> seedSignedIn() async {
    await sessions.write(
      Service.canvas,
      SessionSlots.client,
      CanvasClientCredentials(
        clientId: 'cid',
        clientSecret: 'csec',
        baseUrl: Uri.https('canvas.manchester.ac.uk'),
      ).toJson(),
    );
    await sessions.write(
      Service.canvas,
      SessionSlots.token,
      const CanvasTokens(
        accessToken: 'old_tok',
        refreshToken: 'ref_tok',
        userId: 77,
      ).toJson(),
    );
    await auth.restore();
  }

  Dio makeAuthedDio() {
    final apiDio = Dio()..httpClientAdapter = adapter;
    auth.attachDio(apiDio);
    apiDio.interceptors.addAll([
      auth.interceptor,
      ErrorMappingInterceptor(Service.canvas),
    ]);
    return apiDio;
  }

  test('successful login stores tokens and emits signedIn', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body:
            '{"authorized":true,"result":0,"client_id":"cid","client_secret":"csec","base_url":"https://canvas.manchester.ac.uk"}',
      ),
    );
    browser = FakeLoginBrowser(
      result: LoginBrowserCompleted(
        finalUrl: Uri.parse('https://sso.canvaslms.com/canvas/login?code=abc'),
        cookies: const [],
      ),
    );
    auth = CanvasAuth(
      sessions: sessions,
      browser: browser,
      oauth: CanvasOAuthApi(dio),
      clearServiceData: () async => sessions.clear(Service.canvas),
    );
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '{"access_token":"at","refresh_token":"rt","user":{"id":123}}',
      ),
    );

    final emitted = <SessionState>[];
    final sub = auth.states.listen(emitted.add);

    final outcome = await auth.login();
    await pumpEventQueue();
    await sub.cancel();

    expect(outcome, LoginOutcome.success);
    expect(auth.state, SessionState.signedIn);
    expect(auth.userId, 123);
    expect(emitted, [SessionState.signedIn]);
    expect(browser.requests.single.userAgent, canvasUserAgent);
    expect(await sessions.read(Service.canvas, SessionSlots.token), isNotNull);
  });

  test('cancelled login leaves state signedOut and stores nothing', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body:
            '{"authorized":true,"result":0,"client_id":"cid","client_secret":"csec","base_url":"https://canvas.manchester.ac.uk"}',
      ),
    );
    browser.result = const LoginBrowserCancelled();

    final outcome = await auth.login();
    expect(outcome, LoginOutcome.cancelled);
    expect(auth.state, SessionState.signedOut);
    expect(await sessions.read(Service.canvas, SessionSlots.token), isNull);
  });

  test('interceptor refreshes once on 401 and retries request', () async {
    await seedSignedIn();
    final apiDio = makeAuthedDio();

    adapter.enqueue(const FakeResponse(401, body: '{"errors":[{"message":"unauthorized"}]}'));
    adapter.enqueue(const FakeResponse(200, body: '{"access_token":"new_tok"}'));
    adapter.enqueue(const FakeResponse(200, body: '{"ok":true}'));

    final resp = await apiDio.get<Object?>('https://canvas.manchester.ac.uk/api/v1/courses');
    expect(resp.statusCode, 200);
    expect(resp.data, {'ok': true});
    expect(adapter.requests, hasLength(3));
    expect(
      adapter.requests[2].headers['Authorization'],
      'Bearer new_tok',
    );
  });

  test('concurrent 401 responses share a single refresh call', () async {
    await seedSignedIn();
    final apiDio = makeAuthedDio();

    adapter.enqueue(const FakeResponse(401));
    adapter.enqueue(const FakeResponse(401));
    adapter.enqueue(const FakeResponse(200, body: '{"access_token":"shared_tok"}'));
    adapter.enqueue(const FakeResponse(200, body: '{"r":1}'));
    adapter.enqueue(const FakeResponse(200, body: '{"r":2}'));

    final responses = await Future.wait([
      apiDio.get<Object?>('https://canvas.manchester.ac.uk/api/v1/a'),
      apiDio.get<Object?>('https://canvas.manchester.ac.uk/api/v1/b'),
    ]);

    expect(responses.map((r) => r.statusCode), [200, 200]);
    final tokenPosts = adapter.requests
        .where((r) => r.uri.path.endsWith('/login/oauth2/token'))
        .toList();
    expect(tokenPosts, hasLength(1));
  });

  test('refresh returning 400 invalid_grant marks needsInteractiveLogin and throws NeedsLoginException', () async {
    await seedSignedIn();
    final apiDio = makeAuthedDio();

    adapter.enqueue(const FakeResponse(401));
    adapter.enqueue(const FakeResponse(400, body: '{"error":"invalid_grant"}'));

    await expectLater(
      () => apiDio.get<String>('https://canvas.manchester.ac.uk/api/v1/courses'),
      throwsA(
        isA<DioException>().having(
          (e) => e.error,
          'error',
          isA<NeedsLoginException>(),
        ),
      ),
    );
    expect(auth.state, SessionState.needsInteractiveLogin);
    final tokenPosts = adapter.requests
        .where((r) => r.uri.path.endsWith('/login/oauth2/token'))
        .toList();
    expect(tokenPosts, hasLength(1));
  });

  test('logout during pending refresh discards result and keeps state signedOut', () async {
    await seedSignedIn();
    final gate = Completer<void>();
    final slowOAuth = _DelayedRefreshOAuthApi(dio, gate.future);
    auth = CanvasAuth(
      sessions: sessions,
      browser: browser,
      oauth: slowOAuth,
      clearServiceData: () async {
        clearedCount++;
        await sessions.clear(Service.canvas);
      },
    );
    await auth.restore();

    final refreshFuture = auth.refreshAfterUnauthorized('old_tok');
    await pumpEventQueue();

    // Enqueue revoke response for logout.
    adapter.enqueue(const FakeResponse(200));
    await auth.logout();
    expect(clearedCount, 1);
    expect(auth.state, SessionState.signedOut);

    gate.complete();
    await expectLater(refreshFuture, throwsA(isA<NeedsLoginException>()));

    expect(auth.state, SessionState.signedOut);
    expect(await sessions.read(Service.canvas, SessionSlots.token), isNull);
  });
}

class _DelayedRefreshOAuthApi extends CanvasOAuthApi {
  _DelayedRefreshOAuthApi(super.dio, this.gate);

  final Future<void> gate;

  @override
  Future<String> refresh({
    required CanvasClientCredentials client,
    required String refreshToken,
  }) async {
    await gate;
    return 'late_tok';
  }
}
