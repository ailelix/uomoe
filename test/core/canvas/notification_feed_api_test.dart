import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas/canvas_http.dart';
import 'package:uomoe/core/canvas/notification_feed_api.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late Directory tempDir;
  late FakeHttpAdapter adapter;
  late NotificationFeedApi feed;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('notification_feed_test_');
    adapter = FakeHttpAdapter();
    final dio =
        Dio(BaseOptions(baseUrl: 'https://canvas.manchester.ac.uk/api/v1/'))
          ..httpClientAdapter = adapter
          ..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    final http = CanvasHttp(
      dio: dio,
      cache: CanvasCache(tempDir),
      userId: () => 42,
    );
    feed = NotificationFeedApi(http);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test(
    'inboxConversations parses last_authored_message_at and hits scope=inbox',
    () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body:
              '[{"id":7,"subject":"Hi","workflow_state":"unread",'
              '"last_message":"hello","last_message_at":"2026-12-10T10:00:00Z",'
              '"last_authored_message_at":"2026-12-09T08:00:00Z",'
              '"context_name":"COMP101","participants":[]}]',
        ),
      );

      final conversations = await feed.inboxConversations();

      final uri = adapter.requests.single.uri;
      expect(uri.path, endsWith('/conversations'));
      expect(uri.queryParameters['scope'], 'inbox');
      expect(conversations.single.id, 7);
      expect(
        conversations.single.lastAuthoredMessageAt,
        DateTime.utc(2026, 12, 9, 8),
      );
    },
  );

  test('announcements sends one context code per course', () async {
    adapter.enqueue(const FakeResponse(200, body: '[]'));

    await feed.announcements([1, 2], since: DateTime.utc(2026, 11, 10));

    final uri = adapter.requests.single.uri;
    expect(uri.path, endsWith('/announcements'));
    expect(uri.queryParametersAll['context_codes[]'], ['course_1', 'course_2']);
    expect(uri.queryParameters['start_date'], '2026-11-10T00:00:00.000Z');
  });

  test('announcements with no courses makes no request', () async {
    expect(await feed.announcements([], since: DateTime.utc(2026)), isEmpty);
    expect(adapter.requests, isEmpty);
  });

  test('plannerItems sends the window in UTC', () async {
    adapter.enqueue(const FakeResponse(200, body: '[]'));

    await feed.plannerItems(
      start: DateTime.utc(2026, 12, 10),
      end: DateTime.utc(2026, 12, 24),
    );

    final uri = adapter.requests.single.uri;
    expect(uri.path, endsWith('/planner/items'));
    expect(uri.queryParameters['start_date'], '2026-12-10T00:00:00.000Z');
    expect(uri.queryParameters['end_date'], '2026-12-24T00:00:00.000Z');
    expect(uri.queryParameters['per_page'], '100');
  });

  test('feed calls never write the cache', () async {
    adapter
      ..enqueue(const FakeResponse(200, body: '[]'))
      ..enqueue(const FakeResponse(200, body: '[]'))
      ..enqueue(const FakeResponse(200, body: '[]'))
      ..enqueue(const FakeResponse(200, body: '[{"id":3}]'))
      ..enqueue(const FakeResponse(200, body: '[{"id":3,"name":"COMP101"}]'));

    await feed.plannerItems(
      start: DateTime.utc(2026, 12, 10),
      end: DateTime.utc(2026, 12, 24),
    );
    await feed.inboxConversations();
    await feed.announcements([3], since: DateTime.utc(2026, 11, 10));
    expect(await feed.favoriteCourseIds(), {3});
    expect((await feed.activeCourses()).single.id, 3);

    final files = tempDir.listSync(recursive: true).whereType<File>();
    expect(files, isEmpty);
  });
}
