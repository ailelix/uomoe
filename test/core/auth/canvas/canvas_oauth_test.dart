import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/canvas/canvas_constants.dart';
import 'package:uomoe/core/auth/canvas/canvas_oauth.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';

import '../../../support/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late Dio dio;
  late CanvasOAuthApi oauth;

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    oauth = CanvasOAuthApi(dio);
  });

  test('buildCanvasAuthorizeUrl includes all required query parameters', () {
    final client = CanvasClientCredentials(
      clientId: 'cid',
      clientSecret: 'csec',
      baseUrl: Uri.https('canvas.manchester.ac.uk'),
    );
    final url = buildCanvasAuthorizeUrl(
      client: client,
      codeChallenge: 'chal123',
    );

    expect(url.scheme, 'https');
    expect(url.host, 'canvas.manchester.ac.uk');
    expect(url.path, '/login/oauth2/auth');
    expect(url.queryParameters['client_id'], 'cid');
    expect(url.queryParameters['response_type'], 'code');
    expect(url.queryParameters['mobile'], '1');
    expect(url.queryParameters['purpose'], 'uomoe');
    expect(url.queryParameters['code_challenge'], 'chal123');
    expect(url.queryParameters['code_challenge_method'], 'S256');
    expect(url.queryParameters['redirect_uri'], canvasRedirectUri);
  });

  test(
    'extractCanvasAuthCode and isCanvasAccessDenied parse callback URLs',
    () {
      expect(
        extractCanvasAuthCode(
          Uri.parse('https://sso.canvaslms.com/canvas/login?code=abc123&x=1'),
        ),
        'abc123',
      );
      expect(
        extractCanvasAuthCode(Uri.parse('https://canvas.manchester.ac.uk/')),
        isNull,
      );
      expect(
        isCanvasAccessDenied(
          Uri.parse(
            'https://sso.canvaslms.com/canvas/login?error=access_denied',
          ),
        ),
        isTrue,
      );
    },
  );

  test(
    'mobileVerify parses credentials and sends candroid User-Agent',
    () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"authorized":true,"result":0,"client_id":"1","client_secret":"s","base_url":"https://canvas.manchester.ac.uk"}',
        ),
      );

      final creds = await oauth.mobileVerify();
      expect(creds.clientId, '1');
      expect(creds.clientSecret, 's');
      expect(creds.baseUrl, Uri.parse('https://canvas.manchester.ac.uk'));
      expect(adapter.requests.single.headers['User-Agent'], canvasUserAgent);
      expect(adapter.requests.single.queryParameters['domain'], canvasDomain);
    },
  );

  test(
    'mobileVerify throws ServiceFailureException when result != 0',
    () async {
      adapter.enqueue(
        const FakeResponse(200, body: '{"authorized":false,"result":3}'),
      );

      await expectLater(
        oauth.mobileVerify(),
        throwsA(isA<ServiceFailureException>()),
      );
    },
  );

  // Diagnosing unexpected re-logins needs the server's reason; these fields
  // are OAuth error codes, never credentials.
  test('refresh rejection carries the server error code in detail', () async {
    adapter.enqueue(
      const FakeResponse(
        400,
        body: '{"error":"invalid_grant","error_description":"refresh_token not found"}',
      ),
    );
    final client = CanvasClientCredentials(
      clientId: '1',
      clientSecret: 's',
      baseUrl: Uri.https('canvas.manchester.ac.uk'),
    );
    await expectLater(
      oauth.refresh(client: client, refreshToken: 'rt'),
      throwsA(
        isA<NeedsLoginException>()
            .having(
              (e) => e.detail,
              'detail',
              'refresh rejected: HTTP 400 invalid_grant (refresh_token not found)',
            )
            .having((e) => e.message, 'message', contains('invalid_grant')),
      ),
    );
  });

  test('refresh throws NeedsLoginException on 400 invalid_grant', () async {
    adapter.enqueue(const FakeResponse(400, body: '{"error":"invalid_grant"}'));

    final client = CanvasClientCredentials(
      clientId: '1',
      clientSecret: 's',
      baseUrl: Uri.https('canvas.manchester.ac.uk'),
    );
    await expectLater(
      oauth.refresh(client: client, refreshToken: 'rt'),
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
