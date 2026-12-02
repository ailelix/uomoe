import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/uomoe_core.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  const courseId = 86631;
  const mediaId = '5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107';
  const verifierUrl =
      'https://canvas.manchester.ac.uk/courses/86631/external_tools/sessionless_launch?verifier=v';
  const cdnUrl =
      'https://dub.cdn.nv.instructuremedia.com/x.mp4?Expires=1796300000&Signature=S&Key-Pair-Id=K';
  final launchFormHtml = File(
    'test/fixtures/canvas_studio/lti_launch_form.html',
  ).readAsStringSync();

  late FakeHttpAdapter adapter;
  late Dio dio;
  late DateTime now;
  late List<(int, Uri)> launchCalls;
  late CanvasStudioApi api;

  String launchParamsBody({
    bool lockSeekForward = false,
    bool lockSpeed = false,
  }) =>
      jsonEncode({
        'session': {
          'token': 'T',
          'user': {'id': 21},
        },
        'embed_downloadable': false,
        'embed_lock_seek_forward': lockSeekForward,
        'embed_lock_speed': lockSpeed,
      });

  String perspectiveBody({
    List<Map<String, Object?>>? sources,
    List<Map<String, Object?>>? captions,
  }) =>
      jsonEncode({
        'perspective': {
          'id': 'P',
          'title': 'COMP22111-2026-Video-1-Introduction',
          'media': {
            'id': 14107,
            'title': 'COMP22111-2026-Video-1-Introduction',
            'duration': 932.0,
            'sources': sources ??
                [
                  {
                    'mime_type': 'application/dash+xml',
                    'download_url':
                        'https://eu.nv.instructuremedia.com/drm/JWT/download',
                  },
                ],
            'captions': captions ??
                [
                  {
                    'id': 1,
                    'url': '/api/media_management/caption_files/cap-draft',
                    'status': 'draft',
                  },
                  {
                    'id': 2,
                    'url': '/api/media_management/caption_files/cap-123',
                    'status': 'published',
                  },
                ],
          },
        },
      });

  void enqueueSessionHandshake({
    bool lockSeekForward = false,
    bool lockSpeed = false,
    String ltiParams = 'LP',
  }) {
    adapter.enqueue(FakeResponse(200, body: launchFormHtml));
    adapter.enqueue(
      FakeResponse(
        302,
        headers: {
          'location': ['https://uom.instructuremedia.com/lti-app/x?lti_params=$ltiParams'],
        },
      ),
    );
    adapter.enqueue(
      FakeResponse(
        200,
        body: launchParamsBody(
          lockSeekForward: lockSeekForward,
          lockSpeed: lockSpeed,
        ),
      ),
    );
  }

  void enqueuePerspectiveAndStream({
    List<Map<String, Object?>>? sources,
    List<Map<String, Object?>>? captions,
  }) {
    adapter.enqueue(const FakeResponse(200, body: '{"perspective_id":"P"}'));
    adapter.enqueue(
      FakeResponse(
        200,
        body: perspectiveBody(sources: sources, captions: captions),
      ),
    );
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': [cdnUrl],
        },
      ),
    );
  }

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://uom.instructuremedia.com',
        followRedirects: false,
        validateStatus: (s) => s != null && s >= 200 && s < 400,
      ),
    )
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    now = DateTime.utc(2026, 12, 2, 10, 0);
    launchCalls = [];
    api = CanvasStudioApi(
      launchUrl: (cid, toolUrl) async {
        launchCalls.add((cid, toolUrl));
        return Uri.parse(verifierUrl);
      },
      dio: dio,
      clock: () => now,
    );
  });

  test('resolve runs full LTI chain without cookies and parses video metadata',
      () async {
    enqueueSessionHandshake();
    enqueuePerspectiveAndStream();

    final video = await api.resolve(courseId, mediaId);

    expect(launchCalls, [
      (courseId, Uri.parse('https://uom.instructuremedia.com/lti/launch')),
    ]);
    expect(video.title, 'COMP22111-2026-Video-1-Introduction');
    expect(video.duration, const Duration(seconds: 932));
    expect(video.streamUrl, Uri.parse(cdnUrl));
    expect(
      video.expiresAt,
      DateTime.fromMillisecondsSinceEpoch(1796300000000, isUtc: true),
    );
    expect(
      video.captionsUrl,
      Uri.parse(
        'https://uom.instructuremedia.com/api/media_management/caption_files/cap-123',
      ),
    );
    expect(video.locked, isFalse);

    expect(adapter.requests, hasLength(6));
    // Step 2: GET one-time launch URL
    expect(adapter.requests[0].uri, Uri.parse(verifierUrl));
    expect(adapter.requests[0].method, 'GET');

    // Step 3: POST form urlencoded with every hidden input
    final postReq = adapter.requests[1];
    expect(postReq.method, 'POST');
    expect(
      postReq.uri,
      Uri.parse('https://uom.instructuremedia.com/lti/launch'),
    );
    expect(postReq.contentType, Headers.formUrlEncodedContentType);
    final postedBody = utf8.decode(adapter.requestBodies[1]);
    final postedParams = Uri.splitQueryString(postedBody);
    expect(postedParams, {
      'oauth_signature': 'FAKE',
      'oauth_nonce': 'n',
      'lti_message_type': 'basic-lti-launch-request',
      'custom_canvas_course_id': '86631',
      'context_title': 'COMP22111 & Digital Systems',
      'custom_empty': '',
    });

    // Step 4: GET launch_params
    expect(adapter.requests[2].uri.path, '/api/lti/launch_params');
    expect(adapter.requests[2].uri.queryParameters['lti_params'], 'LP');

    // Step 5: GET lti_perspective with Studio auth header and lti_params
    final step5 = adapter.requests[3];
    expect(
      step5.uri.path,
      '/api/media_management/media/$mediaId/lti_perspective',
    );
    expect(step5.uri.queryParameters['lti_params'], 'LP');
    expect(step5.headers['Authorization'], 'Bearer user_id="21", token="T"');

    // Step 6: GET perspectives/P with Studio auth header
    final step6 = adapter.requests[4];
    expect(step6.uri.path, '/api/media_management/perspectives/P');
    expect(step6.headers['Authorization'], 'Bearer user_id="21", token="T"');

    // Step 7: GET download_url with no Authorization
    final step7 = adapter.requests[5];
    expect(step7.headers.containsKey('Authorization'), isFalse);

    // No request carries a Cookie header
    for (final req in adapter.requests) {
      expect(req.headers.containsKey('Cookie'), isFalse);
      expect(req.headers.containsKey('cookie'), isFalse);
    }
  });

  test('caches course session within 55 minutes and rebuilds after expiry',
      () async {
    enqueueSessionHandshake();
    enqueuePerspectiveAndStream();
    await api.resolve(courseId, mediaId);

    // Second resolve at +30 min reuses session (steps 5-7 only)
    now = now.add(const Duration(minutes: 30));
    enqueuePerspectiveAndStream();
    await api.resolve(courseId, 'other-media-1');

    expect(launchCalls, hasLength(1));
    expect(adapter.requests, hasLength(9)); // 6 + 3

    // Advance past 55 min from creation (+56 min total) -> full LTI chain again
    now = now.add(const Duration(minutes: 26));
    enqueueSessionHandshake(ltiParams: 'LP2');
    enqueuePerspectiveAndStream();
    await api.resolve(courseId, 'other-media-2');

    expect(launchCalls, hasLength(2));
    expect(adapter.requests, hasLength(15)); // 9 + 6
    expect(adapter.requests[12].uri.queryParameters['lti_params'], 'LP2');
  });

  test('rebuilds session once on 401 at step 5 and fails if 401 repeats',
      () async {
    enqueueSessionHandshake(ltiParams: 'LP1');
    adapter.enqueue(const FakeResponse(401, body: 'Unauthorized'));
    enqueueSessionHandshake(ltiParams: 'LP2');
    enqueuePerspectiveAndStream();

    final video = await api.resolve(courseId, mediaId);
    expect(video.title, 'COMP22111-2026-Video-1-Introduction');
    expect(launchCalls, hasLength(2));

    // Advance to clean state and return 401 twice
    now = now.add(const Duration(minutes: 60));
    enqueueSessionHandshake(ltiParams: 'LP3');
    adapter.enqueue(const FakeResponse(401, body: 'Unauthorized'));
    enqueueSessionHandshake(ltiParams: 'LP4');
    adapter.enqueue(const FakeResponse(401, body: 'Unauthorized'));

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(
        isA<ServerRejectedException>()
            .having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
  });

  test('throws ServiceFailureException on step 3 non-302 or missing lti_params',
      () async {
    adapter.enqueue(FakeResponse(200, body: launchFormHtml));
    adapter.enqueue(const FakeResponse(200, body: 'not a redirect'));

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );

    adapter.enqueue(FakeResponse(200, body: launchFormHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': ['https://uom.instructuremedia.com/lti-app/x'],
        },
      ),
    );

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );
  });

  test('throws ServiceFailureException when sources empty or missing download_url',
      () async {
    enqueueSessionHandshake();
    adapter.enqueue(const FakeResponse(200, body: '{"perspective_id":"P"}'));
    adapter.enqueue(FakeResponse(200, body: perspectiveBody(sources: [])));

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );

    enqueuePerspectiveAndStream(
      sources: [
        {'mime_type': 'application/dash+xml'},
      ],
    );
    // Remove the extra 302 enqueued by helper
    // Actually enqueue directly so queue stays clean:
    adapter = FakeHttpAdapter();
    dio.httpClientAdapter = adapter;
    api = CanvasStudioApi(
      launchUrl: (cid, toolUrl) async => Uri.parse(verifierUrl),
      dio: dio,
      clock: () => now,
    );
    enqueueSessionHandshake();
    adapter.enqueue(const FakeResponse(200, body: '{"perspective_id":"P"}'));
    adapter.enqueue(
      FakeResponse(
        200,
        body: perspectiveBody(
          sources: [
            {'mime_type': 'application/dash+xml'},
          ],
        ),
      ),
    );

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );
  });

  test('sets locked to true when embed_lock_speed is true', () async {
    enqueueSessionHandshake(lockSpeed: true);
    enqueuePerspectiveAndStream();

    final video = await api.resolve(courseId, mediaId);
    expect(video.locked, isTrue);
  });

  test('captionsVtt downloads SRT and converts to WebVTT', () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '1\n00:00:01,000 --> 00:00:02,500\nHello, world\n',
      ),
    );

    final vtt = await api.captionsVtt(
      Uri.parse(
        'https://uom.instructuremedia.com/api/media_management/caption_files/cap-123',
      ),
    );

    expect(vtt, 'WEBVTT\n\n1\n00:00:01.000 --> 00:00:02.500\nHello, world\n');
    expect(adapter.requests.single.headers.containsKey('Authorization'), isFalse);
  });

  test('rethrows NeedsLoginException from launchUrl callback', () async {
    final failingApi = CanvasStudioApi(
      launchUrl: (_, _) async => throw const NeedsLoginException(Service.canvas),
      dio: dio,
    );

    await expectLater(
      failingApi.resolve(courseId, mediaId),
      throwsA(isA<NeedsLoginException>()),
    );
  });

  test(
      'step 2 follows Canvas 302 with ephemeral CookieJar and strips cookies for Studio/CDN steps',
      () async {
    // Hop 1: 302 with Set-Cookie + relative Location on canvas.manchester.ac.uk
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'set-cookie': ['canvas_session=x; path=/; secure; HttpOnly'],
          'location': ['/courses/86631/external_tools/sessionless_launch?verifier=v2'],
        },
      ),
    );
    // Hop 2: 200 form HTML, then steps 3..7
    adapter.enqueue(FakeResponse(200, body: launchFormHtml));
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': ['https://uom.instructuremedia.com/lti-app/x?lti_params=LP'],
        },
      ),
    );
    adapter.enqueue(FakeResponse(200, body: launchParamsBody()));
    enqueuePerspectiveAndStream();

    final video = await api.resolve(courseId, mediaId);

    expect(video.title, 'COMP22111-2026-Video-1-Introduction');
    expect(adapter.requests, hasLength(7));

    // Hop 1 has no cookie; Hop 2 goes to resolved Canvas URL and carries Cookie.
    expect(adapter.requests[0].headers['cookie'], isNull);
    expect(
      adapter.requests[1].uri,
      Uri.parse(
        'https://canvas.manchester.ac.uk/courses/86631/external_tools/sessionless_launch?verifier=v2',
      ),
    );
    expect(adapter.requests[1].headers['cookie'], 'canvas_session=x');

    // Step 3 (Studio POST) and steps 4..7 carry no Cookie header.
    for (final req in adapter.requests.skip(2)) {
      expect(req.headers.containsKey('Cookie'), isFalse);
      expect(req.headers.containsKey('cookie'), isFalse);
    }
  });

  test('step 2 throws ServiceFailureException on redirect to a non-Canvas host',
      () async {
    adapter.enqueue(
      const FakeResponse(
        302,
        headers: {
          'location': ['https://evil.example.com/login'],
        },
      ),
    );

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );
  });

  test('step 2 throws ServiceFailureException when redirects exceed 5 hops',
      () async {
    for (var i = 0; i < 6; i++) {
      adapter.enqueue(
        FakeResponse(
          302,
          headers: {
            'location': [
              'https://canvas.manchester.ac.uk/courses/86631/external_tools/sessionless_launch?hop=$i',
            ],
          },
        ),
      );
    }

    await expectLater(
      api.resolve(courseId, mediaId),
      throwsA(isA<ServiceFailureException>()),
    );
    expect(adapter.requests, hasLength(6));
  });

  test('download saves video and converts SRT captions into VideoDownloadStore',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('studio_dl_test_');
    addTearDown(() => tempDir.delete(recursive: true));
    final store = VideoDownloadStore(tempDir);

    enqueueSessionHandshake();
    enqueuePerspectiveAndStream();
    adapter.enqueue(
      const FakeResponse(
        200,
        body: '1\n00:00:01,000 --> 00:00:02,500\nHi\n',
      ),
    );
    adapter.enqueue(const FakeResponse.bytes(200, [1, 2, 3]));

    final downloaded = await api.download(store, courseId, mediaId);
    expect(downloaded.key, studioDownloadKey(courseId, mediaId));
    expect(downloaded.title, 'COMP22111-2026-Video-1-Introduction');
    expect(await downloaded.video.readAsBytes(), [1, 2, 3]);
    expect(
      await downloaded.captions!.readAsString(),
      'WEBVTT\n\n1\n00:00:01.000 --> 00:00:02.500\nHi\n',
    );
  });

  test('download saves Studio video without captions when captions return 404',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('studio_dl_test_');
    addTearDown(() => tempDir.delete(recursive: true));
    final store = VideoDownloadStore(tempDir);

    enqueueSessionHandshake();
    enqueuePerspectiveAndStream();
    adapter.enqueue(const FakeResponse(404, body: 'Not found'));
    adapter.enqueue(const FakeResponse.bytes(200, [1, 2, 3]));

    final downloaded = await api.download(store, courseId, mediaId);
    expect(downloaded.key, studioDownloadKey(courseId, mediaId));
    expect(await downloaded.video.readAsBytes(), [1, 2, 3]);
    expect(downloaded.captions, isNull);
  });
}
