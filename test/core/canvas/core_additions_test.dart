import 'dart:convert';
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
    tempDir = await Directory.systemTemp.createTemp('core_additions_test_');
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

  // start_date used to carry the exact current instant, so every call had a
  // different URL and the cache could never be reused.
  test('watchAllAnnouncements uses a day-granular start_date so the cache is reused',
      () async {
    adapter.enqueue(const FakeResponse(200, body: '[]'));
    await client.dashboard.watchAllAnnouncements([7]).toList();

    final query = adapter.requests.single.uri.queryParameters;
    expect(query['start_date'], '2026-11-01T00:00:00.000Z');

    now = now.add(const Duration(minutes: 20));
    final second = await client.dashboard.watchAllAnnouncements([7]).toList();
    expect(second, hasLength(1));
    expect(adapter.requests, hasLength(1), reason: 'fresh cache hit, no network');
  });

  group('§9.1 planner overrides', () {
    test('PlannerItem.fromJson parses planner_override when present and null when absent', () {
      final withOverride = PlannerItem.fromJson(const {
        'plannable_type': 'assignment',
        'plannable_id': 55,
        'plannable': {'id': 55, 'title': 'Lab 1'},
        'planner_override': {
          'id': 7,
          'marked_complete': true,
          'dismissed': false,
        },
      });
      expect(withOverride.override, isNotNull);
      expect(withOverride.override!.id, 7);
      expect(withOverride.override!.markedComplete, isTrue);

      final withoutOverride = PlannerItem.fromJson(const {
        'plannable_type': 'assignment',
        'plannable_id': 56,
        'plannable': {'id': 56, 'title': 'Lab 2'},
        'planner_override': null,
      });
      expect(withoutOverride.override, isNull);
    });

    test('markTodoComplete POSTs planner/overrides when override is null and invalidates planner cache', () async {
      final start = DateTime.utc(2026, 12, 1);
      final end = DateTime.utc(2026, 12, 29);

      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"plannable_type":"assignment","plannable_id":55,"plannable":{"id":55,"title":"Lab 1"}}]',
        ),
      );
      final initial =
          await client.dashboard.watchPlanner(start: start, end: end).first;
      expect(initial.single.override, isNull);

      adapter.enqueue(
        const FakeResponse(
          201,
          body: '{"id":7,"marked_complete":true}',
        ),
      );
      final created = await client.dashboard.markTodoComplete(
        initial.single,
        complete: true,
      );
      expect(created.id, 7);
      expect(created.markedComplete, isTrue);

      final req = adapter.requests[1];
      expect(req.method, 'POST');
      expect(req.uri.path, '/api/v1/planner/overrides');
      final body =
          jsonDecode(utf8.decode(adapter.requestBodies[1])) as Map<String, Object?>;
      expect(body, {
        'plannable_type': 'assignment',
        'plannable_id': 55,
        'marked_complete': true,
      });

      // Planner cache was invalidated so watchPlanner hits network again even while fresh.
      adapter.enqueue(
        const FakeResponse(
          200,
          body:
              '[{"plannable_type":"assignment","plannable_id":55,"plannable":{"id":55,"title":"Lab 1"},"planner_override":{"id":7,"marked_complete":true}}]',
        ),
      );
      final refreshed =
          await client.dashboard.watchPlanner(start: start, end: end).toList();
      expect(adapter.requests, hasLength(3));
      expect(refreshed, hasLength(1));
      expect(refreshed.single.single.override?.id, 7);
      expect(refreshed.single.single.override?.markedComplete, isTrue);
    });

    test('markTodoComplete PUTs planner/overrides/:id when override exists and invalidates planner cache', () async {
      final start = DateTime.utc(2026, 12, 1);
      final end = DateTime.utc(2026, 12, 29);

      adapter.enqueue(
        const FakeResponse(
          200,
          body:
              '[{"plannable_type":"assignment","plannable_id":55,"plannable":{"id":55,"title":"Lab 1"},"planner_override":{"id":7,"marked_complete":true}}]',
        ),
      );
      final initial =
          await client.dashboard.watchPlanner(start: start, end: end).first;

      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id":7,"marked_complete":false}',
        ),
      );
      final updated = await client.dashboard.markTodoComplete(
        initial.single,
        complete: false,
      );
      expect(updated.id, 7);
      expect(updated.markedComplete, isFalse);

      final req = adapter.requests[1];
      expect(req.method, 'PUT');
      expect(req.uri.path, '/api/v1/planner/overrides/7');
      final body =
          jsonDecode(utf8.decode(adapter.requestBodies[1])) as Map<String, Object?>;
      expect(body, {'marked_complete': false});

      adapter.enqueue(const FakeResponse(200, body: '[]'));
      await client.dashboard.watchPlanner(start: start, end: end).toList();
      expect(adapter.requests, hasLength(3));
    });
  });

  group('§9.2 course tabs', () {
    test('watchTabs GETs courses/:id/tabs and parses CourseTab fields', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '['
              '{"id":"home","label":"Home","type":"internal","position":1,"html_url":"/courses/10"},'
              '{"id":"context_external_tool_123","label":"Piazza","type":"external","hidden":true,"position":5,"html_url":"/courses/10/external_tools/123"}'
              ']',
        ),
      );

      final tabs = await client.courses.watchTabs(10).first;
      expect(tabs, hasLength(2));
      expect(tabs[0].id, 'home');
      expect(tabs[0].label, 'Home');
      expect(tabs[0].type, 'internal');
      expect(tabs[0].hidden, isFalse);
      expect(tabs[0].position, 1);
      expect(tabs[0].htmlUrl, '/courses/10');

      expect(tabs[1].id, 'context_external_tool_123');
      expect(tabs[1].label, 'Piazza');
      expect(tabs[1].type, 'external');
      expect(tabs[1].hidden, isTrue);
      expect(tabs[1].position, 5);
      expect(tabs[1].htmlUrl, '/courses/10/external_tools/123');

      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/courses/10/tabs');
    });
  });

  group('§9.5 favorite courses', () {
    test('watchFavoriteCourseIds GETs users/self/favorites/courses across pages', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"id":101,"name":"COMP101"}]',
          headers: {
            'content-type': ['application/json'],
            'link': [
              '<https://canvas.manchester.ac.uk/api/v1/users/self/favorites/courses?page=2&per_page=100>; rel="next"',
            ],
          },
        ),
      );
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '[{"id":202,"name":"COMP202"}]',
        ),
      );

      final ids = await client.courses.watchFavoriteCourseIds().first;
      expect(ids, {101, 202});
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.first.method, 'GET');
      expect(adapter.requests.first.uri.path, '/api/v1/users/self/favorites/courses');
    });
  });

  group('§9.7 model additions and submission history', () {
    test('Course.fromJson parses default_view and hide_final_grades', () {
      final course = Course.fromJson(const {
        'id': 10,
        'name': 'Algorithms',
        'default_view': 'wiki',
        'hide_final_grades': true,
      });
      expect(course.defaultView, 'wiki');
      expect(course.hideFinalGrades, isTrue);

      final minimal = Course.fromJson(const {'id': 11, 'name': 'OS'});
      expect(minimal.defaultView, isNull);
      expect(minimal.hideFinalGrades, isFalse);
    });

    test('CanvasModule.fromJson parses prerequisite_module_ids and require_sequential_progress', () {
      final module = CanvasModule.fromJson(const {
        'id': 3,
        'name': 'Week 2',
        'position': 2,
        'prerequisite_module_ids': [1, 2],
        'require_sequential_progress': true,
      });
      expect(module.prerequisiteModuleIds, [1, 2]);
      expect(module.requireSequentialProgress, isTrue);

      final minimal = CanvasModule.fromJson(const {'id': 4, 'name': 'Week 3'});
      expect(minimal.prerequisiteModuleIds, isEmpty);
      expect(minimal.requireSequentialProgress, isFalse);
    });

    test('Submission.fromJson parses excused, attempt, and submission_history', () {
      final submission = Submission.fromJson(const {
        'id': 90,
        'excused': true,
        'attempt': 2,
        'submission_history': [
          {'id': 90, 'attempt': 1, 'score': 50.0, 'grade': '50'},
          {'id': 90, 'attempt': 2, 'score': 85.0, 'grade': '85', 'excused': true},
        ],
      });
      expect(submission.excused, isTrue);
      expect(submission.attempt, 2);
      expect(submission.history, hasLength(2));
      expect(submission.history[0].attempt, 1);
      expect(submission.history[0].score, 50.0);
      expect(submission.history[1].attempt, 2);
      expect(submission.history[1].excused, isTrue);

      final minimal = Submission.fromJson(const {'id': 91});
      expect(minimal.excused, isFalse);
      expect(minimal.attempt, isNull);
      expect(minimal.history, isEmpty);
    });

    test('watchMySubmission includes submission_history query parameter', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id":90,"attempt":2,"excused":false,"submission_history":[{"id":90,"attempt":1}]}',
        ),
      );

      final sub = await client.assignments.watchMySubmission(10, 20).first;
      expect(sub.attempt, 2);
      expect(sub.history, hasLength(1));

      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/courses/10/assignments/20/submissions/self');
      expect(
        req.uri.queryParametersAll['include[]'],
        containsAll([
          'submission_comments',
          'rubric_assessment',
          'submission_history',
        ]),
      );
    });
  });

  group('§9.3 external tools sessionless launch', () {
    test('launchUrlForTab extracts numeric tool id from context_external_tool_123 and is never cached', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"url":"https://tool.example/launch?token=one"}',
        ),
      );
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"url":"https://tool.example/launch?token=two"}',
        ),
      );

      final first = await client.externalTools.launchUrlForTab(
        courseId: 10,
        tabId: 'context_external_tool_123',
      );
      final second = await client.externalTools.launchUrlForTab(
        courseId: 10,
        tabId: 'context_external_tool_123',
      );

      expect(first, Uri.parse('https://tool.example/launch?token=one'));
      expect(second, Uri.parse('https://tool.example/launch?token=two'));
      expect(adapter.requests, hasLength(2));

      final req = adapter.requests.first;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/courses/10/external_tools/sessionless_launch');
      expect(req.uri.queryParameters, {'id': '123'});
    });

    test('launchUrlForTab rejects malformed tabId with ServiceFailureException', () async {
      await expectLater(
        client.externalTools.launchUrlForTab(courseId: 10, tabId: 'home'),
        throwsA(isA<ServiceFailureException>()),
      );
      await expectLater(
        client.externalTools.launchUrlForTab(
          courseId: 10,
          tabId: 'context_external_tool_abc',
        ),
        throwsA(isA<ServiceFailureException>()),
      );
      expect(adapter.requests, isEmpty);
    });
  });

  group('§9.4 authenticated web session URL', () {
    test('authenticatedUrl calls root /login/session_token with return_to and auth header, never cached', () async {
      final target = Uri.parse('https://canvas.manchester.ac.uk/courses/10/users');
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"session_url":"https://canvas.manchester.ac.uk/login/session_token/abc"}',
        ),
      );
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"session_url":"https://canvas.manchester.ac.uk/login/session_token/def"}',
        ),
      );

      final first = await client.webSession.authenticatedUrl(target);
      final second = await client.webSession.authenticatedUrl(target);

      expect(
        first,
        Uri.parse('https://canvas.manchester.ac.uk/login/session_token/abc'),
      );
      expect(
        second,
        Uri.parse('https://canvas.manchester.ac.uk/login/session_token/def'),
      );
      expect(adapter.requests, hasLength(2));

      final req = adapter.requests.first;
      expect(req.method, 'GET');
      expect(req.uri.scheme, 'https');
      expect(req.uri.host, 'canvas.manchester.ac.uk');
      expect(req.uri.path, '/login/session_token');
      expect(req.uri.queryParameters, {'return_to': target.toString()});
      expect(req.headers['Authorization'], 'Bearer test-token');
    });

    test('authenticatedUrl throws ServiceFailureException when session_url missing', () async {
      adapter.enqueue(const FakeResponse(200, body: '{}'));

      await expectLater(
        client.webSession.authenticatedUrl(
          Uri.parse('https://canvas.manchester.ac.uk/courses/10'),
        ),
        throwsA(isA<ServiceFailureException>()),
      );
    });
  });

  group('§9.6 file preview URL', () {
    test('previewUrl GETs files/:id with include[]=enhanced_preview_url and is never cached', () async {
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id":99,"preview_url":"https://canvadocs.example/view/1"}',
        ),
      );
      adapter.enqueue(
        const FakeResponse(
          200,
          body: '{"id":99,"preview_url":"/courses/10/files/99/file_preview"}',
        ),
      );

      final first = await client.files.previewUrl(99);
      final second = await client.files.previewUrl(99);

      expect(first, Uri.parse('https://canvadocs.example/view/1'));
      expect(
        second,
        Uri.parse('https://canvas.manchester.ac.uk/courses/10/files/99/file_preview'),
      );
      expect(adapter.requests, hasLength(2));

      final req = adapter.requests.first;
      expect(req.method, 'GET');
      expect(req.uri.path, '/api/v1/files/99');
      expect(
        req.uri.queryParametersAll['include[]'],
        ['enhanced_preview_url'],
      );
    });

    test('previewUrl returns null when preview_url is absent or null', () async {
      adapter.enqueue(const FakeResponse(200, body: '{"id":99}'));
      adapter.enqueue(const FakeResponse(200, body: '{"id":99,"preview_url":null}'));

      expect(await client.files.previewUrl(99), isNull);
      expect(await client.files.previewUrl(99), isNull);
    });
  });
}
