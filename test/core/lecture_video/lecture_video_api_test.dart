import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  const id = '00000000-097c-a479-0000-01a1103a0400';
  final fullHtml =
      File('test/fixtures/lecture_video/embedded_full.html').readAsStringSync();

  late FakeHttpAdapter adapter;
  late Dio dio;
  late LectureVideoApi api;

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://video.manchester.ac.uk',
        followRedirects: false,
        validateStatus: (s) => s != null && s >= 200 && s < 400,
      ),
    )..httpClientAdapter = adapter;
    api = LectureVideoApi(dio);
  });

  test('resolve fetches embed and 302 redirect without auth or cookies', () async {
    const stream =
        'https://distribution.prod.media.its.manchester.ac.uk/x.mp4?Expires=1796243660&Signature=FAKE&Key-Pair-Id=K';
    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': [stream],
        },
      ),
    );

    final video = await api.resolve(id);

    expect(video.videoId, id);
    expect(video.title, 'COMP22111 - 06-Oct');
    expect(video.streamUrl, Uri.parse(stream));
    expect(
      video.expiresAt,
      DateTime.fromMillisecondsSinceEpoch(1796243660 * 1000, isUtc: true),
    );
    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[0].uri.path, '/embedded/$id');
    expect(adapter.requests[1].uri.path, '/weblounge-files/$id');
    for (final req in adapter.requests) {
      expect(req.headers.containsKey('Authorization'), isFalse);
      expect(req.headers.containsKey('Cookie'), isFalse);
    }
  });

  test('resolve throws ServiceFailureException if /weblounge-files returns 200', () async {
    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(const FakeResponse(200, body: 'not a redirect'));

    await expectLater(
      api.resolve(id),
      throwsA(isA<ServiceFailureException>()),
    );
  });

  test('resolve maps 404 to ServerRejectedException(404)', () async {
    adapter.enqueue(const FakeResponse(404, body: 'Not found'));

    await expectLater(
      api.resolve(id),
      throwsA(
        isA<ServerRejectedException>().having((e) => e.statusCode, 'statusCode', 404),
      ),
    );
  });

  test('resolve maps 401 to ServerRejectedException(401) rather than NeedsLoginException',
      () async {
    adapter.enqueue(const FakeResponse(401, body: 'Unauthorized'));

    await expectLater(
      api.resolve(id),
      throwsA(
        isA<ServerRejectedException>().having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
  });

  test('resolve maps connection error to OfflineException', () async {
    adapter.enqueueError(DioExceptionType.connectionError);

    await expectLater(
      api.resolve(id),
      throwsA(isA<OfflineException>()),
    );
  });

  test('info caches in memory for repeated calls with the same videoId', () async {
    adapter.enqueue(FakeResponse(200, body: fullHtml));

    final first = await api.info(id);
    final second = await api.info(id);

    expect(first.title, 'COMP22111 - 06-Oct');
    expect(second.title, 'COMP22111 - 06-Oct');
    expect(adapter.requests, hasLength(1));
  });

  test('info drops cached entry on error so retry makes a new request', () async {
    adapter.enqueueError(DioExceptionType.connectionError);
    adapter.enqueue(FakeResponse(200, body: fullHtml));

    await expectLater(api.info(id), throwsA(isA<OfflineException>()));
    final info = await api.info(id);

    expect(info.title, 'COMP22111 - 06-Oct');
    expect(adapter.requests, hasLength(2));
  });

  test('captions downloads WebVTT text from absolute URL', () async {
    const vtt = 'WEBVTT\n\n00:00:00.000 --> 00:00:02.000\nHello\n';
    adapter.enqueue(const FakeResponse(200, body: vtt));

    final result = await api.captions(
      Uri.parse('https://distribution.prod.media.its.manchester.ac.uk/sub.vtt'),
    );

    expect(result, vtt);
    expect(
      adapter.requests.single.uri.toString(),
      'https://distribution.prod.media.its.manchester.ac.uk/sub.vtt',
    );
  });

  test('thumbnailUrl builds preview URL', () {
    expect(
      api.thumbnailUrl(id),
      Uri.parse(
        'https://video.manchester.ac.uk/weblounge-previews/$id?style=videolist-preview',
      ),
    );
  });

  test('download saves video and captions into VideoDownloadStore', () async {
    final tempDir = await Directory.systemTemp.createTemp('lecture_dl_test_');
    addTearDown(() => tempDir.delete(recursive: true));
    final store = VideoDownloadStore(tempDir);

    const stream =
        'https://distribution.prod.media.its.manchester.ac.uk/x.mp4?Expires=1796243660&Signature=FAKE&Key-Pair-Id=K';
    const vtt = 'WEBVTT\n\n00:00:00.000 --> 00:00:02.000\nHello\n';

    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(302, headers: {'location': [stream]}),
    );
    adapter.enqueue(const FakeResponse(200, body: vtt));
    adapter.enqueue(const FakeResponse.bytes(200, [1, 2, 3]));

    final downloaded = await api.download(store, id);
    expect(downloaded.key, lectureDownloadKey(id));
    expect(downloaded.title, 'COMP22111 - 06-Oct');
    expect(await downloaded.video.readAsBytes(), [1, 2, 3]);
    expect(await downloaded.captions!.readAsString(), vtt);
  });

  test('download saves video without captions when captions return 404',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('lecture_dl_test_');
    addTearDown(() => tempDir.delete(recursive: true));
    final store = VideoDownloadStore(tempDir);

    const stream =
        'https://distribution.prod.media.its.manchester.ac.uk/x.mp4?Expires=1796243660&Signature=FAKE&Key-Pair-Id=K';

    adapter.enqueue(FakeResponse(200, body: fullHtml));
    adapter.enqueue(
      const FakeResponse(302, headers: {'location': [stream]}),
    );
    adapter.enqueue(const FakeResponse(404, body: 'Not found'));
    adapter.enqueue(const FakeResponse.bytes(200, [1, 2, 3]));

    final downloaded = await api.download(store, id);
    expect(downloaded.key, lectureDownloadKey(id));
    expect(await downloaded.video.readAsBytes(), [1, 2, 3]);
    expect(downloaded.captions, isNull);
  });
}
