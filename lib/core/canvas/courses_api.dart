import 'canvas_http.dart';
import 'models/course.dart';
import 'models/json_helpers.dart';
import 'models/user.dart';

class CoursesApi {
  CoursesApi(this._http);

  final CanvasHttp _http;

  Stream<CanvasUser> watchSelf({bool forceNetwork = false}) {
    return _http.watch(
      'users/self/profile',
      (json) => CanvasUser.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Stream<List<Course>> watchCourses({bool forceNetwork = false}) {
    return _http.watchAll(
      'courses',
      Course.fromJson,
      query: const {
        'enrollment_state': 'active',
        'include[]': ['total_scores', 'term', 'course_image'],
      },
      forceNetwork: forceNetwork,
    );
  }

  Stream<Course> watchCourse(int id, {bool forceNetwork = false}) {
    return _http.watch(
      'courses/$id',
      (json) => Course.fromJson(asJsonMap(json)),
      query: const {
        'include[]': ['total_scores', 'syllabus_body'],
      },
      forceNetwork: forceNetwork,
    );
  }
}
