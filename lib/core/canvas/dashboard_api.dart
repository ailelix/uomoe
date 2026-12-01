import 'dart:async';

import 'assignments_api.dart';
import 'canvas_http.dart';
import 'courses_api.dart';
import 'models/announcement.dart';
import 'models/discussion.dart';
import 'models/grades.dart';
import 'models/json_helpers.dart';
import 'models/planner_item.dart';

class DashboardApi {
  DashboardApi(
    this._http,
    this._courses,
    this._assignments, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final CanvasHttp _http;
  final CoursesApi _courses;
  final AssignmentsApi _assignments;
  final DateTime Function() _clock;

  Stream<List<PlannerItem>> watchPlanner({
    required DateTime start,
    required DateTime end,
    bool forceNetwork = false,
  }) {
    return _http.watchAll(
      'planner/items',
      PlannerItem.fromJson,
      query: {
        'start_date': start.toUtc().toIso8601String(),
        'end_date': end.toUtc().toIso8601String(),
      },
      forceNetwork: forceNetwork,
    );
  }

  Future<PlannerOverride> markTodoComplete(
    PlannerItem item, {
    required bool complete,
  }) {
    final existing = item.override;
    if (existing == null) {
      return _http.send(
        'POST',
        'planner/overrides',
        (json) => PlannerOverride.fromJson(asJsonMap(json)),
        data: {
          'plannable_type': item.plannableType,
          'plannable_id': item.plannableId,
          'marked_complete': complete,
        },
        invalidates: const ['planner/'],
      );
    }
    return _http.send(
      'PUT',
      'planner/overrides/${existing.id}',
      (json) => PlannerOverride.fromJson(asJsonMap(json)),
      data: {'marked_complete': complete},
      invalidates: const ['planner/'],
    );
  }

  Stream<List<Announcement>> watchAllAnnouncements(
    List<int> courseIds, {
    bool forceNetwork = false,
  }) {
    if (courseIds.isEmpty) return Stream.value(const []);
    // Day-granular (UTC midnight) so the request URL — and therefore the
    // cache key — stays identical for a whole day instead of changing every
    // millisecond.
    final now = _clock().toUtc();
    final start = DateTime.utc(now.year, now.month, now.day)
        .subtract(const Duration(days: 30));
    return _http.watchAll(
      'announcements',
      Announcement.fromJson,
      query: {
        'context_codes[]': [for (final id in courseIds) 'course_$id'],
        'start_date': start.toIso8601String(),
      },
      forceNetwork: forceNetwork,
    );
  }

  Stream<List<CourseGrade>> watchCourseGrades({bool forceNetwork = false}) {
    return _courses.watchCourses(forceNetwork: forceNetwork).map(
          (courses) => [
            for (final c in courses)
              CourseGrade(
                courseId: c.id,
                courseName: c.name,
                courseCode: c.courseCode,
                currentScore: c.currentScore,
                currentGrade: c.currentGrade,
                finalScore: c.finalScore,
                finalGrade: c.finalGrade,
              ),
          ],
        );
  }

  Stream<List<AssignmentGrade>> watchAssignmentGrades(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _assignments
        .watchAssignments(courseId, forceNetwork: forceNetwork)
        .map(
          (assignments) => [
            for (final a in assignments)
              AssignmentGrade(
                assignmentId: a.id,
                assignmentName: a.name,
                pointsPossible: a.pointsPossible,
                score: a.submission?.score,
                grade: a.submission?.grade,
                gradedAt: a.submission?.gradedAt,
                dueAt: a.dueAt,
                late: a.submission?.late ?? false,
                missing: a.submission?.missing ?? false,
              ),
          ],
        );
  }

  Future<int> inboxUnreadCount() {
    return _http.getNetworkOnly(
      'conversations/unread_count',
      (json) {
        final map = asJsonMap(json);
        final raw = map['unread_count'];
        if (raw is num) return raw.toInt();
        return int.tryParse('$raw') ?? 0;
      },
    );
  }

  Stream<CourseUnread> watchCourseUnread(
    int courseId, {
    bool forceNetwork = false,
  }) {
    final discussions = _http.watchAll(
      'courses/$courseId/discussion_topics',
      DiscussionTopic.fromJson,
      forceNetwork: forceNetwork,
    );
    final announcements = _http.watchAll(
      'courses/$courseId/discussion_topics',
      DiscussionTopic.fromJson,
      query: const {'only_announcements': 'true'},
      forceNetwork: forceNetwork,
    );
    return _combineLatest2(discussions, announcements, (dList, aList) {
      final dSum = dList.fold<int>(0, (sum, t) => sum + t.unreadCount);
      final aSum = aList.fold<int>(0, (sum, t) => sum + t.unreadCount);
      return CourseUnread(
        courseId: courseId,
        discussionsUnread: dSum,
        announcementsUnread: aSum,
      );
    });
  }
}

Stream<R> _combineLatest2<A, B, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  R Function(A a, B b) combine,
) {
  final controller = StreamController<R>();
  A? lastA;
  B? lastB;
  var hasA = false;
  var hasB = false;
  var doneA = false;
  var doneB = false;
  late StreamSubscription<A> subA;
  late StreamSubscription<B> subB;

  void maybeEmit() {
    if (hasA && hasB && !controller.isClosed) {
      controller.add(combine(lastA as A, lastB as B));
    }
  }

  void maybeClose() {
    if (doneA && doneB && !controller.isClosed) {
      controller.close();
    }
  }

  controller.onListen = () {
    subA = streamA.listen(
      (a) {
        lastA = a;
        hasA = true;
        maybeEmit();
      },
      onError: controller.addError,
      onDone: () {
        doneA = true;
        maybeClose();
      },
    );
    subB = streamB.listen(
      (b) {
        lastB = b;
        hasB = true;
        maybeEmit();
      },
      onError: controller.addError,
      onDone: () {
        doneB = true;
        maybeClose();
      },
    );
  };

  controller.onCancel = () async {
    await subA.cancel();
    await subB.cancel();
  };

  return controller.stream;
}
