import '../common/errors.dart';
import 'canvas_http.dart';
import 'courses_api.dart';
import 'models/announcement.dart';
import 'models/json_helpers.dart';
import 'models/module.dart';
import 'models/page.dart';

class ContentApi {
  ContentApi(this._http, this._courses);

  final CanvasHttp _http;
  final CoursesApi _courses;

  Stream<List<CanvasModule>> watchModules(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watchAll(
      'courses/$courseId/modules',
      CanvasModule.fromJson,
      query: const {
        'include[]': ['items', 'content_details'],
      },
      forceNetwork: forceNetwork,
    );
  }

  Stream<List<CanvasPageSummary>> watchPages(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watchAll(
      'courses/$courseId/pages',
      CanvasPageSummary.fromJson,
      query: const {
        'sort': 'title',
        'order': 'asc',
      },
      forceNetwork: forceNetwork,
    );
  }

  Stream<CanvasPage> watchPage(
    int courseId,
    String pageUrl, {
    bool forceNetwork = false,
  }) {
    final encoded = Uri.encodeComponent(pageUrl);
    return _http.watch(
      'courses/$courseId/pages/$encoded',
      (json) => CanvasPage.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Stream<CanvasPage?> watchFrontPage(
    int courseId, {
    bool forceNetwork = false,
  }) async* {
    try {
      await for (final page in _http.watch<CanvasPage?>(
        'courses/$courseId/front_page',
        (json) => CanvasPage.fromJson(asJsonMap(json)),
        forceNetwork: forceNetwork,
      )) {
        yield page;
      }
    } on ServerRejectedException catch (e) {
      if (e.statusCode == 404) {
        yield null;
        return;
      }
      rethrow;
    }
  }

  Stream<String?> watchSyllabus(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _courses
        .watchCourse(courseId, forceNetwork: forceNetwork)
        .map((c) => c.syllabusBody);
  }

  Stream<List<Announcement>> watchCourseAnnouncements(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watchAll(
      'announcements',
      Announcement.fromJson,
      query: {
        'context_codes[]': 'course_$courseId',
      },
      forceNetwork: forceNetwork,
    );
  }
}
