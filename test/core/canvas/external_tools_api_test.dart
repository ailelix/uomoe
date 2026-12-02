import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas/canvas_http.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'dart:io';

import '../../support/fake_http_adapter.dart';

void main() {
  late Directory tempDir;
  late FakeHttpAdapter adapter;
  late ExternalToolsApi api;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('external_tools_test_');
    adapter = FakeHttpAdapter();
    final dio = Dio(
      BaseOptions(baseUrl: 'https://canvas.manchester.ac.uk/api/v1/'),
    )
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    final http = CanvasHttp(
      dio: dio,
      cache: CanvasCache(tempDir),
      userId: () => 42,
    );
    api = ExternalToolsApi(http);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('sessionlessLaunchUrl requests sessionless_launch with url query param',
      () async {
    adapter.enqueue(
      const FakeResponse(
        200,
        body:
            '{"id": 9, "name": "Studio", "url": "https://canvas.manchester.ac.uk/courses/86631/external_tools/sessionless_launch?verifier=abc"}',
      ),
    );

    final result = await api.sessionlessLaunchUrl(
      courseId: 86631,
      toolUrl: Uri.parse('https://uom.instructuremedia.com/lti/launch'),
    );

    expect(
      result,
      Uri.parse(
        'https://canvas.manchester.ac.uk/courses/86631/external_tools/sessionless_launch?verifier=abc',
      ),
    );
    expect(
      adapter.requests.single.uri.path,
      '/api/v1/courses/86631/external_tools/sessionless_launch',
    );
    expect(
      adapter.requests.single.uri.queryParameters['url'],
      'https://uom.instructuremedia.com/lti/launch',
    );
  });
}
