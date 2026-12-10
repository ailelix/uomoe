import 'package:dio/dio.dart';

import '../storage/canvas_cache.dart';
import '../storage/download_store.dart';
import 'assignments_api.dart';
import 'canvas_http.dart';
import 'content_api.dart';
import 'courses_api.dart';
import 'dashboard_api.dart';
import 'discussions_api.dart';
import 'external_tools_api.dart';
import 'file_upload.dart';
import 'files_api.dart';
import 'inbox_api.dart';
import 'notification_feed_api.dart';
import 'web_session_api.dart';

/// Facade grouping all Canvas API clients.
class CanvasClient {
  factory CanvasClient({
    required Dio dio,
    required Dio bareDio,
    required CanvasCache cache,
    required DownloadStore downloads,
    required int? Function() userId,
    DateTime Function()? clock,
  }) {
    final http = CanvasHttp(
      dio: dio,
      cache: cache,
      userId: userId,
      clock: clock,
    );
    final uploader = CanvasFileUploader(authed: dio, bare: bareDio);
    final courses = CoursesApi(http);
    final assignments = AssignmentsApi(http, uploader);
    return CanvasClient._(
      courses: courses,
      content: ContentApi(http, courses),
      files: FilesApi(http, downloads, downloadDio: bareDio),
      assignments: assignments,
      discussions: DiscussionsApi(http),
      inbox: InboxApi(http, uploader),
      dashboard: DashboardApi(http, courses, assignments, clock: clock),
      externalTools: ExternalToolsApi(http),
      webSession: WebSessionApi(http),
      notificationFeed: NotificationFeedApi(http),
    );
  }

  const CanvasClient._({
    required this.courses,
    required this.content,
    required this.files,
    required this.assignments,
    required this.discussions,
    required this.inbox,
    required this.dashboard,
    required this.externalTools,
    required this.webSession,
    required this.notificationFeed,
  });

  final CoursesApi courses;
  final ContentApi content;
  final FilesApi files;
  final AssignmentsApi assignments;
  final DiscussionsApi discussions;
  final InboxApi inbox;
  final DashboardApi dashboard;
  final ExternalToolsApi externalTools;
  final WebSessionApi webSession;
  final NotificationFeedApi notificationFeed;
}
