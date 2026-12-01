import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/auth/resource_booker/rb_http_login.dart';

import '../../../support/fake_http_adapter.dart';
import 'rb_token_test.dart';

void main() {
  late FakeHttpAdapter adapter;
  late Dio dio;
  late CookieJar jar;
  late RbHttpLogin login;
  late RbConfig config;

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio(
      BaseOptions(
        followRedirects: false,
        validateStatus: (s) => s != null && s < 500,
      ),
    )..httpClientAdapter = adapter;
    jar = CookieJar();
    login = RbHttpLogin(dio: dio, jar: jar);
    config = RbConfig(
      apiBase: Uri.parse('https://api.example/api/'),
      clientId: 'Manchester_1',
      authorizeUrl: Uri.parse('https://sciauth-core.scientia.com/issue/oauth'),
      redirectUrl: Uri.parse('https://resourcebooker.manchester.ac.uk'),
    );
  });

  test('completes ls-check redirect flow and forwards Set-Cookie headers', () async {
    final jwt = makeJwt(2000000000);
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': ['https://shib.manchester.ac.uk/sso?execution=e1s1'],
          'set-cookie': ['sci=1; Path=/; HttpOnly'],
        },
      ),
    );
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '''
<form action="/sso?execution=e1s1" method="post">
  <input type="hidden" name="csrf_token" value="c1"/>
  <input type="hidden" name="shib_idp_ls_supported" value=""/>
</form>
''',
        headers: {
          'content-type': ['text/html'],
          'set-cookie': ['shib_sess=abc; Path=/; HttpOnly'],
        },
      ),
    );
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

    final result = await login.run(config);
    expect(result, isA<RbHttpLoginSuccess>());
    expect((result as RbHttpLoginSuccess).token.accessToken, jwt);

    expect(adapter.requests, hasLength(3));
    expect(adapter.requests[2].headers['cookie'], contains('shib_sess=abc'));
    final postBody = utf8.decode(adapter.requestBodies[2]);
    expect(postBody, contains('shib_idp_ls_supported=true'));
  });

  // Mirrors the live trace of a Silent Refresh with an existing IdP session
  // (2026-12-01): authorize → SSO → SSO?execution → "Saving Session
  // Information" write page → SAML POST → token.
  test('existing IdP session: passes the client-storage write page', () async {
    final jwt = makeJwt(2000000000);
    adapter
      ..enqueue(const FakeResponse(302, headers: {
        'location': [
          'https://shib.manchester.ac.uk/shibboleth-idp/profile/SAML2/Redirect/SSO?SAMLRequest=x&RelayState=y',
        ],
      }))
      ..enqueue(const FakeResponse(302, headers: {
        'location': ['/shibboleth-idp/profile/SAML2/Redirect/SSO?execution=e2s1'],
      }))
      ..enqueue(const FakeResponse(200, headers: {
        'content-type': ['text/html'],
      }, body: '''
<form action="/shibboleth-idp/profile/SAML2/Redirect/SSO?execution=e2s1" method="post">
  <input type="hidden" name="csrf_token" value="c2"/>
  <input type="hidden" name="shib_idp_ls_exception.shib_idp_session_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_success.shib_idp_session_ss" value="false"/>
  <input type="hidden" name="_eventId_proceed" value=""/>
</form>
'''))
      ..enqueue(const FakeResponse(200, headers: {
        'content-type': ['text/html'],
      }, body: '''
<form action="https://sciauth-core.scientia.com/Authentication/SamlPost" method="post">
  <input type="hidden" name="SAMLResponse" value="resp"/>
  <input type="hidden" name="RelayState" value="rs"/>
</form>
'''))
      ..enqueue(FakeResponse(302, headers: {
        'location': [
          'https://resourcebooker.manchester.ac.uk/#access_token=$jwt&expires_in=7200',
        ],
      }));

    final result = await login.run(config);

    expect(result, isA<RbHttpLoginSuccess>());
    expect(adapter.requests[3].method, 'POST');
    final writeBody = Uri.splitQueryString(utf8.decode(adapter.requestBodies[3]));
    expect(writeBody['csrf_token'], 'c2');
    expect(writeBody['shib_idp_ls_success.shib_idp_session_ss'], 'true');
    expect(adapter.requests[4].uri.path, '/Authentication/SamlPost');
  });

  test('handles SAMLResponse auto-post unchanged', () async {
    final jwt = makeJwt(2000000000);
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '''
<form action="https://sciauth-core.scientia.com/Saml2/Acs" method="post">
  <input type="hidden" name="SAMLResponse" value="ABC+123=="/>
</form>
''',
        headers: {'content-type': ['text/html']},
      ),
    );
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

    final result = await login.run(config);
    expect(result, isA<RbHttpLoginSuccess>());
    final postBody = utf8.decode(adapter.requestBodies[1]);
    expect(
      Uri.splitQueryString(postBody)['SAMLResponse'],
      'ABC+123==',
    );
  });

  test('login form without credentials returns needsInteractive without posting', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '''
<form action="https://shib.manchester.ac.uk/login" method="post">
  <input type="hidden" name="csrf_token" value="c2"/>
  <input type="text" name="j_username"/>
  <input type="password" name="j_password"/>
</form>
''',
        headers: {'content-type': ['text/html']},
      ),
    );

    final result = await login.run(config);
    expect(result, isA<RbHttpLoginNeedsInteractive>());
    expect(adapter.requests, hasLength(1));
  });

  test('login form with credentials submits j_username and j_password', () async {
    final jwt = makeJwt(2000000000);
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '''
<form action="https://shib.manchester.ac.uk/login" method="post">
  <input type="hidden" name="csrf_token" value="c2"/>
  <input type="text" name="j_username"/>
  <input type="password" name="j_password"/>
</form>
''',
        headers: {'content-type': ['text/html']},
      ),
    );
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

    final result = await login.run(
      config,
      credentials: const RbCredentials(username: 'u', password: 'p'),
    );
    expect(result, isA<RbHttpLoginSuccess>());
    final fields = Uri.splitQueryString(utf8.decode(adapter.requestBodies[1]));
    expect(fields['j_username'], 'u');
    expect(fields['j_password'], 'p');
    expect(fields['csrf_token'], 'c2');
  });

  test('restarts at most once on Stale Request then returns needsInteractive', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '<html><body>Stale Request</body></html>',
        headers: {'content-type': ['text/html']},
      ),
    );
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '<html><body>Stale Request</body></html>',
        headers: {'content-type': ['text/html']},
      ),
    );

    final result = await login.run(config);
    expect(result, isA<RbHttpLoginNeedsInteractive>());
    expect(
      adapter.requests
          .where((r) => r.uri.host == 'sciauth-core.scientia.com')
          .length,
      2,
    );
  });

  test('stops after 20 hops and returns needsInteractive', () async {
    for (var i = 0; i < 25; i++) {
      adapter.enqueue(
        FakeResponse(
          302,
          headers: {
            'location': ['https://shib.manchester.ac.uk/hop$i'],
          },
        ),
      );
    }

    final result = await login.run(config);
    expect(result, isA<RbHttpLoginNeedsInteractive>());
    expect(adapter.requests, hasLength(20));
  });
}
