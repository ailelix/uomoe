import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas/canvas_http.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late Directory tempDir;
  late DateTime now;
  late CanvasCache cache;
  late FakeHttpAdapter adapter;
  late Dio dio;
  late CanvasHttp http;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('canvas_http_test_');
    now = DateTime.utc(2026, 12, 1, 10, 0, 0);
    cache = CanvasCache(tempDir, clock: () => now);
    adapter = FakeHttpAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://canvas.manchester.ac.uk/api/v1/'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    http = CanvasHttp(
      dio: dio,
      cache: cache,
      userId: () => 42,
      clock: () => now,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('no cache emits one network result and caches it', () async {
    adapter.enqueue(const FakeResponse(200, body: '{"name":"COMP101"}'));

    final items = await http
        .watch('courses/1', (j) => (j as Map)['name'] as String)
        .toList();

    expect(items, ['COMP101']);
    expect(adapter.requests, hasLength(1));

    // Subsequent call within 1h uses fresh cache without network.
    now = now.add(const Duration(minutes: 30));
    final cachedItems = await http
        .watch('courses/1', (j) => (j as Map)['name'] as String)
        .toList();
    expect(cachedItems, ['COMP101']);
    expect(adapter.requests, hasLength(1));
  });

  test('stale cache + network ok emits cached then network in order', () async {
    adapter.enqueue(const FakeResponse(200, body: '{"v":1}'));
    await http.watch('courses/1', (j) => (j as Map)['v'] as int).toList();

    now = now.add(const Duration(hours: 2));
    adapter.enqueue(const FakeResponse(200, body: '{"v":2}'));

    final items = await http
        .watch('courses/1', (j) => (j as Map)['v'] as int)
        .toList();
    expect(items, [1, 2]);
  });

  test('stale cache + offline emits cached and closes without error', () async {
    adapter.enqueue(const FakeResponse(200, body: '{"v":1}'));
    await http.watch('courses/1', (j) => (j as Map)['v'] as int).toList();

    now = now.add(const Duration(hours: 2));
    adapter.enqueueError(DioExceptionType.connectionError);

    final items = await http
        .watch('courses/1', (j) => (j as Map)['v'] as int)
        .toList();
    expect(items, [1]);
  });

  test('no cache + offline emits OfflineException', () async {
    adapter.enqueueError(DioExceptionType.connectionError);

    await expectLater(
      http.watch('courses/1', (j) => j).toList(),
      throwsA(isA<OfflineException>()),
    );
  });

  test('forceNetwork skips fresh cache', () async {
    adapter.enqueue(const FakeResponse(200, body: '{"v":1}'));
    await http.watch('courses/1', (j) => (j as Map)['v'] as int).toList();

    adapter.enqueue(const FakeResponse(200, body: '{"v":2}'));
    final items = await http
        .watch(
          'courses/1',
          (j) => (j as Map)['v'] as int,
          forceNetwork: true,
        )
        .toList();

    expect(items, [2]);
    expect(adapter.requests, hasLength(2));
  });

  test('watchAll follows Link rel=next across 3 pages and merges list', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '[{"id":1}]',
        headers: {
          'content-type': ['application/json'],
          'link': [
            '<https://canvas.manchester.ac.uk/api/v1/courses?page=2&per_page=100>; rel="next"',
          ],
        },
      ),
    );
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '[{"id":2}]',
        headers: {
          'content-type': ['application/json'],
          'link': [
            '<https://canvas.manchester.ac.uk/api/v1/courses?page=3&per_page=100>; rel="next"',
          ],
        },
      ),
    );
    adapter.enqueue(const FakeResponse(200, body: '[{"id":3}]'));

    final list = await http
        .watchAll('courses', (m) => m['id'] as int)
        .first;
    expect(list, [1, 2, 3]);
    expect(adapter.requests, hasLength(3));
  });

  test('send invalidates matching cached entries', () async {
    adapter.enqueue(const FakeResponse(200, body: '[{"id":5}]'));
    await http.watchAll('courses/1/assignments', (m) => m['id']).toList();

    adapter.enqueue(const FakeResponse(201, body: '{"id":99}'));
    await http.send(
      'POST',
      'courses/1/assignments/5/submissions',
      (j) => (j as Map)['id'],
      data: {'body': 'hi'},
      invalidates: const ['courses/1/assignments'],
    );

    adapter.enqueue(const FakeResponse(200, body: '[{"id":5,"done":true}]'));
    final reloaded = await http
        .watchAll('courses/1/assignments', (m) => m['done'])
        .toList();
    expect(reloaded, [
      [true],
    ]);
  });

  test('corrupt cached JSON is treated as miss and replaced by network', () async {
    const url = 'https://canvas.manchester.ac.uk/api/v1/courses/1';
    await cache.put('42|$url', '{not json');

    adapter.enqueue(const FakeResponse(200, body: '{"name":"Fixed"}'));
    final items = await http
        .watch('courses/1', (j) => (j as Map)['name'] as String)
        .toList();
    expect(items, ['Fixed']);
  });
}
