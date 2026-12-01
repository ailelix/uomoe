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
    tempDir = await Directory.systemTemp.createTemp('files_watch_file_test_');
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

  group('FilesApi.watchFile', () {
    test('GETs files/:id and parses CanvasFile fields', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{'
              '"id": 77,'
              '"folder_id": 12,'
              '"display_name": "Lecture 1.pdf",'
              '"filename": "lecture_1.pdf",'
              '"content-type": "application/pdf",'
              '"size": 204800,'
              '"url": "https://canvas.manchester.ac.uk/files/77/download?verifier=abc",'
              '"updated_at": "2026-11-30T15:30:00Z",'
              '"locked_for_user": false'
              '}',
        ),
      );

      final file = await client.files.watchFile(77).single;

      expect(file.id, 77);
      expect(file.folderId, 12);
      expect(file.displayName, 'Lecture 1.pdf');
      expect(file.filename, 'lecture_1.pdf');
      expect(file.contentType, 'application/pdf');
      expect(file.size, 204800);
      expect(
        file.url,
        Uri.parse(
          'https://canvas.manchester.ac.uk/files/77/download?verifier=abc',
        ),
      );
      expect(file.updatedAt, DateTime.utc(2026, 11, 30, 15, 30));
      expect(file.lockedForUser, isFalse);

      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/files/77');
    });

    test('uses cache while fresh, refreshes when stale or forceNetwork', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id": 88, "display_name": "v1.png", "content_type": "image/png", "size": 100}',
        ),
      );

      final first = await client.files.watchFile(88).toList();
      expect(first, hasLength(1));
      expect(first.single.displayName, 'v1.png');
      expect(adapter.requests, hasLength(1));

      // Fresh cache: no network call.
      final cached = await client.files.watchFile(88).toList();
      expect(cached, hasLength(1));
      expect(cached.single.displayName, 'v1.png');
      expect(adapter.requests, hasLength(1));

      // Stale cache: emits cached first, then network update.
      now = now.add(const Duration(hours: 2));
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id": 88, "display_name": "v2.png", "content_type": "image/png", "size": 200}',
        ),
      );
      final staleThenFresh = await client.files.watchFile(88).toList();
      expect(staleThenFresh, hasLength(2));
      expect(staleThenFresh[0].displayName, 'v1.png');
      expect(staleThenFresh[1].displayName, 'v2.png');
      expect(adapter.requests, hasLength(2));

      // forceNetwork bypasses fresh cache.
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id": 88, "display_name": "v3.png", "content_type": "image/png", "size": 300}',
        ),
      );
      final forced = await client.files
          .watchFile(88, forceNetwork: true)
          .toList();
      expect(forced, hasLength(1));
      expect(forced.single.displayName, 'v3.png');
      expect(adapter.requests, hasLength(3));
    });

    test('propagates ServerRejectedException on 403/404', () async {
      adapter.enqueue(const FakeResponse(404, body: '{"errors":[{"message":"not found"}]}'));

      await expectLater(
        client.files.watchFile(999).last,
        throwsA(
          isA<ServerRejectedException>().having(
            (e) => e.statusCode,
            'statusCode',
            404,
          ),
        ),
      );
    });
  });
}
