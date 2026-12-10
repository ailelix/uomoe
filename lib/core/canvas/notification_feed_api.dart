import '../common/errors.dart';
import 'canvas_http.dart';
import 'models/announcement.dart';
import 'models/conversation.dart';
import 'models/course.dart';
import 'models/json_helpers.dart';
import 'models/planner_item.dart';

/// Network-only Canvas queries for notification checks.
///
/// Runs from background isolates and desktop timers alongside the UI, so it
/// never reads or writes the Canvas disk cache, and only fetches first pages.
class NotificationFeedApi {
  NotificationFeedApi(this._http);

  final CanvasHttp _http;

  Future<List<PlannerItem>> plannerItems({
    required DateTime start,
    required DateTime end,
  }) {
    return _list('planner/items', PlannerItem.fromJson, {
      'start_date': start.toUtc().toIso8601String(),
      'end_date': end.toUtc().toIso8601String(),
      'per_page': 100,
    });
  }

  Future<List<Conversation>> inboxConversations() {
    return _list('conversations', Conversation.fromJson, const {
      'scope': 'inbox',
      'per_page': 30,
    });
  }

  Future<List<Announcement>> announcements(
    List<int> courseIds, {
    required DateTime since,
  }) async {
    if (courseIds.isEmpty) return const [];
    return _list('announcements', Announcement.fromJson, {
      'context_codes[]': [for (final id in courseIds) 'course_$id'],
      'start_date': since.toUtc().toIso8601String(),
      'per_page': 50,
    });
  }

  Future<List<Course>> activeCourses() {
    return _list('courses', Course.fromJson, const {
      'enrollment_state': 'active',
      'include[]': ['total_scores', 'term', 'course_image'],
      'per_page': 100,
    });
  }

  Future<Set<int>> favoriteCourseIds() async {
    final ids = await _list(
      'users/self/favorites/courses',
      (json) => (json['id'] as num).toInt(),
      const {'per_page': 100},
    );
    return ids.toSet();
  }

  Future<List<T>> _list<T>(
    String path,
    T Function(Map<String, Object?>) parse,
    Map<String, Object?> query,
  ) {
    return _http.getNetworkOnly(path, (json) {
      if (json is! List) {
        throw ServiceFailureException('Expected JSON array from $path');
      }
      return [for (final item in json) parse(asJsonMap(item))];
    }, query: query);
  }
}
