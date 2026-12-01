import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';
import 'package:uomoe/core/uomoe_core.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late Directory tempDir;
  late DateTime now;
  late CanvasCache cache;
  late DownloadStore downloads;
  late FakeHttpAdapter adapter;
  late Dio dio;
  late CanvasClient client;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('content_pages_test_');
    now = DateTime.utc(2026, 12, 1, 10, 0, 0);
    cache = CanvasCache(Directory('${tempDir.path}/cache'), clock: () => now);
    downloads = DownloadStore(Directory('${tempDir.path}/downloads'));
    adapter = FakeHttpAdapter();
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://canvas.manchester.ac.uk/api/v1/',
        headers: const {'Authorization': 'Bearer test-token'},
      ),
    )
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));

    final bareDio = Dio()..httpClientAdapter = FakeHttpAdapter();
    client = CanvasClient(
      dio: dio,
      bareDio: bareDio,
      cache: cache,
      downloads: downloads,
      userId: () => 42,
      clock: () => now,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ContentApi.watchPages', () {
    test('GETs courses/:id/pages sorted by title asc and parses CanvasPageSummary', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '['
              '{"url":"welcome","title":"Welcome","front_page":true,"updated_at":"2026-11-20T09:30:00Z"},'
              '{"url":"week-1-notes","title":"Week 1 Notes","front_page":false,"updated_at":null},'
              '{"url":"glossary","title":"Glossary"}'
              ']',
        ),
      );

      final pages = await client.content.watchPages(88155).first;
      expect(pages, hasLength(3));

      expect(pages[0].url, 'welcome');
      expect(pages[0].title, 'Welcome');
      expect(pages[0].frontPage, isTrue);
      expect(pages[0].updatedAt, DateTime.utc(2026, 11, 20, 9, 30));

      expect(pages[1].url, 'week-1-notes');
      expect(pages[1].title, 'Week 1 Notes');
      expect(pages[1].frontPage, isFalse);
      expect(pages[1].updatedAt, isNull);

      expect(pages[2].url, 'glossary');
      expect(pages[2].title, 'Glossary');
      expect(pages[2].frontPage, isFalse);
      expect(pages[2].updatedAt, isNull);

      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/courses/88155/pages');
      expect(req.uri.queryParameters['sort'], 'title');
      expect(req.uri.queryParameters['order'], 'asc');
      expect(req.uri.queryParameters['per_page'], '100');
    });

    test('follows pagination via watchAll and supports forceNetwork', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"url":"a-page","title":"A Page"}]',
          headers: {
            'content-type': ['application/json'],
            'link': [
              '<https://canvas.manchester.ac.uk/api/v1/courses/10/pages?sort=title&order=asc&page=2&per_page=100>; rel="next"',
            ],
          },
        ),
      );
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"url":"b-page","title":"B Page","front_page":true}]',
        ),
      );

      final initial = await client.content.watchPages(10).first;
      expect(initial.map((p) => p.url), ['a-page', 'b-page']);
      expect(initial[1].frontPage, isTrue);
      expect(adapter.requests, hasLength(2));

      // Fresh cache hit does not issue a network request.
      final cached = await client.content.watchPages(10).toList();
      expect(cached, hasLength(1));
      expect(adapter.requests, hasLength(2));

      // forceNetwork bypasses cache.
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"url":"c-page","title":"C Page"}]',
        ),
      );
      final forced =
          await client.content.watchPages(10, forceNetwork: true).toList();
      expect(forced, hasLength(1));
      expect(forced.single.single.url, 'c-page');
      expect(adapter.requests, hasLength(3));
    });
  });
}
