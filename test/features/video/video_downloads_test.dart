import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/video/video_downloads.dart';
import 'package:uomoe/features/video/video_source.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  const videoId = '00000000-097c-a479-0000-01a1103a0400';

  late Directory tempDir;
  late FakeHttpAdapter adapter;
  late VideoDownloadStore store;
  late ProviderContainer container;
  late String fullHtml;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('video_downloads_test_');
    adapter = FakeHttpAdapter();
    store = VideoDownloadStore(tempDir);
    fullHtml = File(
      'test/fixtures/lecture_video/embedded_no_captions.html',
    ).readAsStringSync();

    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://video.manchester.ac.uk',
        followRedirects: false,
        validateStatus: (s) => s != null && s >= 200 && s < 400,
      ),
    )
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));

    container = ProviderContainer(
      overrides: [
        videoDownloadStoreProvider.overrideWithValue(store),
        lectureVideoApiProvider.overrideWithValue(LectureVideoApi(dio)),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('start saves video, clears active state, and populates downloadedVideosProvider',
      () async {
    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {'location': ['https://cdn.example.com/v.mp4']},
      ),
    );
    adapter.enqueue(const FakeResponse.bytes(200, [10, 20, 30]));

    const source = LectureSource(videoId);
    await container
        .read(videoDownloadsProvider.notifier)
        .start(source, 'Lecture');

    expect(container.read(videoDownloadsProvider), isEmpty);
    final listed = await container.read(downloadedVideosProvider.future);
    expect(listed.map((v) => v.key), [source.downloadKey]);
  });

  test('swallows DioExceptionType.cancel without throwing and removes key',
      () async {
    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {'location': ['https://cdn.example.com/v.mp4']},
      ),
    );
    adapter.enqueueError(DioExceptionType.cancel);

    const source = LectureSource(videoId);
    await container
        .read(videoDownloadsProvider.notifier)
        .start(source, 'Lecture');

    expect(container.read(videoDownloadsProvider), isEmpty);
    expect(await store.find(source.downloadKey), isNull);
  });

  test('rethrows non-cancel errors and clears active key', () async {
    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {'location': ['https://cdn.example.com/v.mp4']},
      ),
    );
    adapter.enqueueError(DioExceptionType.connectionError);

    const source = LectureSource(videoId);
    await expectLater(
      container.read(videoDownloadsProvider.notifier).start(source, 'Lecture'),
      throwsA(isA<OfflineException>()),
    );

    expect(container.read(videoDownloadsProvider), isEmpty);
    expect(await store.find(source.downloadKey), isNull);
  });
}
