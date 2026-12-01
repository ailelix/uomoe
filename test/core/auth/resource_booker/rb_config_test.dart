import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/common/errors.dart';

import '../../../support/fake_http_adapter.dart';

void main() {
  test('parseRbApiBase decodes meta environment config', () {
    final encoded = Uri.encodeComponent(
      jsonEncode({
        'API': {'HOST': 'https://h.example', 'NAMESPACE': 'api'},
      }),
    );
    final html = '''
<!doctype html><html><head>
<meta name="scientia-resourcebooker/config/environment" content="$encoded">
</head><body></body></html>
''';

    expect(parseRbApiBase(html), Uri.parse('https://h.example/api/'));
  });

  test('parseRbApiBase throws ServiceFailureException when meta is missing', () {
    expect(
      () => parseRbApiBase('<html><head></head></html>'),
      throwsA(isA<ServiceFailureException>()),
    );
  });

  test('RbConfig.buildAuthorizeUri formats OAuth implicit parameters', () {
    final config = RbConfig(
      apiBase: Uri.parse('https://h.example/api/'),
      clientId: 'Manchester_123',
      authorizeUrl: Uri.parse('https://sciauth-core.scientia.com/issue/oauth'),
      redirectUrl: Uri.parse('https://resourcebooker.manchester.ac.uk'),
    );

    final uri = config.buildAuthorizeUri();
    expect(uri.queryParameters['response_type'], 'token');
    expect(uri.queryParameters['client_id'], 'Manchester_123');
    expect(uri.queryParameters['scope'], rbScope);
    expect(
      uri.queryParameters['redirect_uri'],
      'https://resourcebooker.manchester.ac.uk',
    );
    expect(uri.queryParameters.containsKey('entityID'), isFalse);
  });

  test('RbConfigApi.fetch loads homepage and WebsiteConfig with Origin header', () async {
    final adapter = FakeHttpAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final api = RbConfigApi(dio);

    final encoded = Uri.encodeComponent(
      jsonEncode({
        'API': {
          'HOST': 'https://scientia-eu-v4-3-api-d3-02.azurewebsites.net',
          'NAMESPACE': 'api',
        },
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
            '{"ClientId":"Manchester_26507615581739","BaseUrl":"https://sciauth-core.scientia.com/issue/oauth","RedirectUrl":"https://resourcebooker.manchester.ac.uk","EntityId":null}',
      ),
    );

    final config = await api.fetch();
    expect(config.clientId, 'Manchester_26507615581739');
    expect(
      config.apiBase,
      Uri.parse('https://scientia-eu-v4-3-api-d3-02.azurewebsites.net/api/'),
    );
    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[1].headers['Origin'], rbSiteOrigin);
  });
}
