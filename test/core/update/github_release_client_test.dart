import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/update/app_semver.dart';
import 'package:uomoe/core/update/github_release_client.dart';

import '../../support/fake_http_adapter.dart';

String _releaseJson(String tagName) => jsonEncode({
  'tag_name': tagName,
  'html_url': 'https://github.com/ailelix/uomoe/releases/tag/$tagName',
  'body_html': '<p>Notes for $tagName</p>',
  'assets': const <Object?>[],
});

void main() {
  late FakeHttpAdapter adapter;
  late Dio dio;
  late GithubReleaseClient client;

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    client = GithubReleaseClient(
      dio: dio,
      repositoryUrl: Uri.parse('https://github.com/ailelix/uomoe'),
    );
  });

  test('fetchLatest hits releases/latest with html+json accept header', () async {
    adapter.enqueue(FakeResponse(200, body: _releaseJson('v1.2.0')));

    final release = await client.fetchLatest();

    expect(adapter.requests, hasLength(1));
    final req = adapter.requests.single;
    expect(
      req.uri.toString(),
      'https://api.github.com/repos/ailelix/uomoe/releases/latest',
    );
    expect(req.headers['accept'], 'application/vnd.github.html+json');
    expect(release.tagName, 'v1.2.0');
    expect(release.version, const AppSemver(1, 2, 0));
  });

  test('fetchByTag hits /releases/tags/<tag>', () async {
    adapter.enqueue(FakeResponse(200, body: _releaseJson('v1.1.2')));

    final release = await client.fetchByTag('v1.1.2');

    expect(adapter.requests, hasLength(1));
    final req = adapter.requests.single;
    expect(
      req.uri.toString(),
      'https://api.github.com/repos/ailelix/uomoe/releases/tags/v1.1.2',
    );
    expect(req.headers['accept'], 'application/vnd.github.html+json');
    expect(release?.tagName, 'v1.1.2');
  });

  test('fetchByTag returns null on 404', () async {
    adapter.enqueue(const FakeResponse(404, body: '{"message":"Not Found"}'));

    final release = await client.fetchByTag('v9.9.9');
    expect(release, isNull);
  });

  test('fetchLatest throws on 403', () async {
    adapter.enqueue(const FakeResponse(403, body: '{"message":"rate limit"}'));

    await expectLater(client.fetchLatest(), throwsA(isA<DioException>()));
  });

  test('fetchText downloads plain text content', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body: 'abc123  uomoe-1.2.0-android-arm64-v8a.apk\n',
        headers: {
          'content-type': ['text/plain'],
        },
      ),
    );

    final text = await client.fetchText(
      Uri.parse('https://example.com/SHA256SUMS.txt'),
    );
    expect(text, 'abc123  uomoe-1.2.0-android-arm64-v8a.apk\n');
  });
}
