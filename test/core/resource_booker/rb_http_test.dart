import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/resource_booker/rb_http.dart';

import '../../support/fake_http_adapter.dart';

// Scientia resolves the institution from Origin even for Bearer requests;
// without it the API answers 500 NullReferenceException (seen on 2026-12-01).
void main() {
  late FakeHttpAdapter adapter;
  late RbHttp http;

  setUp(() {
    adapter = FakeHttpAdapter();
    http = RbHttp(
      dio: Dio()..httpClientAdapter = adapter,
      config: () async => RbConfig(
        apiBase: Uri.parse('https://api.example/api/'),
        clientId: 'c',
        authorizeUrl: Uri.parse('https://auth.example/issue/oauth'),
        redirectUrl: Uri.parse(rbSiteOrigin),
      ),
    );
  });

  void expectInstitutionHeaders(RequestOptions o) {
    expect(o.headers['Origin'], 'https://resourcebooker.manchester.ac.uk');
    expect(o.headers['Referer'], 'https://resourcebooker.manchester.ac.uk/');
  }

  test('GET sends Origin and Referer', () async {
    adapter.enqueue(const FakeResponse(200, body: '{}'));
    await http.get('UserProfile', (j) => j);
    expectInstitutionHeaders(adapter.requests.single);
  });

  test('POST JSON sends Origin and Referer', () async {
    adapter.enqueue(const FakeResponse(200, body: '{}'));
    await http.postJson('BookingTypes/x/BookingRequests', (j) => j, data: {});
    expectInstitutionHeaders(adapter.requests.single);
  });

  test('POST form sends Origin and Referer', () async {
    adapter.enqueue(const FakeResponse(200));
    await http.postForm('BookingRequests/Cancel/1');
    expectInstitutionHeaders(adapter.requests.single);
  });
}
