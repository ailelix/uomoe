import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/canvas/canvas_auth.dart';
import 'auth/canvas/canvas_constants.dart';
import 'auth/canvas/canvas_oauth.dart';
import 'auth/login_browser/headless_login_browser.dart';
import 'auth/login_browser/login_browser.dart';
import 'auth/login_browser/platform_login_browser.dart';
import 'auth/resource_booker/rb_auth.dart';
import 'auth/resource_booker/rb_config.dart';
import 'auth/resource_booker/rb_http_login.dart';
import 'canvas/canvas_client.dart';
import 'canvas/canvas_http.dart';
import 'canvas_studio/canvas_studio_api.dart';
import 'common/error_mapping.dart';
import 'common/service.dart';
import 'lecture_video/lecture_video_api.dart';
import 'lecture_video/lecture_video_id.dart';
import 'resource_booker/rb_client.dart';
import 'resource_booker/rb_http.dart';
import 'storage/core_storage.dart';
import 'storage/download_store.dart';
import 'storage/image_cache_store.dart';
import 'storage/video_download_store.dart';

export 'auth/canvas/canvas_auth.dart' show CanvasAuth;
export 'auth/resource_booker/rb_auth.dart' show RbAuth;
export 'auth/resource_booker/rb_http_login.dart' show RbCredentials;
export 'auth/service_auth.dart' show ServiceAuth;
export 'canvas/assignments_api.dart' show AssignmentsApi;
export 'canvas/canvas_client.dart' show CanvasClient;
export 'canvas/content_api.dart' show ContentApi;
export 'canvas/courses_api.dart' show CoursesApi;
export 'canvas/dashboard_api.dart' show DashboardApi;
export 'canvas/discussions_api.dart' show DiscussionsApi;
export 'canvas/external_tools_api.dart' show ExternalToolsApi;
export 'canvas/file_upload.dart' show UploadSource;
export 'canvas/files_api.dart' show CanvasFileVideo, FilesApi;
export 'canvas/media_attachment.dart' show canvasMediaFileIdOf;
export 'canvas/inbox_api.dart' show InboxApi;
export 'canvas/notification_feed_api.dart' show NotificationFeedApi;
export 'canvas/web_session_api.dart' show WebSessionApi;
export 'canvas/models/announcement.dart';
export 'canvas/models/assignment.dart';
export 'canvas/models/conversation.dart';
export 'canvas/models/course.dart';
export 'canvas/models/discussion.dart';
export 'canvas/models/file.dart';
export 'canvas/models/grades.dart';
export 'canvas/models/module.dart';
export 'canvas/models/page.dart';
export 'canvas/models/planner_item.dart';
export 'canvas/models/submission.dart';
export 'canvas/models/user.dart';
export 'canvas_studio/canvas_studio_api.dart'
    show CanvasStudioApi, StudioVideo;
export 'canvas_studio/studio_embed.dart' show StudioEmbed, studioEmbedOf;
export 'common/errors.dart';
export 'common/london_time.dart';
export 'common/paged.dart';
export 'common/service.dart';
export 'lecture_video/embed_page_parser.dart' show parseEmbedPage;
export 'lecture_video/lecture_video_api.dart' show LectureVideoApi;
export 'lecture_video/lecture_video_id.dart' show lectureVideoIdOf;
export 'lecture_video/lecture_video_models.dart';
export 'resource_booker/models/booking.dart';
export 'resource_booker/models/booking_form.dart';
export 'resource_booker/models/booking_type.dart';
export 'resource_booker/models/busy_time.dart';
export 'resource_booker/models/institution_settings.dart';
export 'resource_booker/models/profile.dart';
export 'resource_booker/models/resource.dart';
export 'resource_booker/rb_client.dart' show RbClient;
export 'storage/download_store.dart' show DownloadStore, DownloadedFile;
export 'storage/image_cache_store.dart' show ImageCacheStore;
export 'storage/video_download_store.dart'
    show
        DownloadedVideo,
        VideoDownloadStore,
        canvasMediaDownloadKey,
        lectureDownloadKey,
        studioDownloadKey;

/// Public entry point owning authentication, storage, and API clients for
/// Canvas and Resource Booker.
class UomoeCore {
  const UomoeCore._({
    required this.canvasAuth,
    required this.resourceBookerAuth,
    required this.canvas,
    required this.resourceBooker,
    required this.lectureVideos,
    required this.studio,
    required this.downloads,
    required this.videoDownloads,
    required this.imageCache,
  });

  final CanvasAuth canvasAuth;
  final RbAuth resourceBookerAuth;
  final CanvasClient canvas;
  final RbClient resourceBooker;
  final LectureVideoApi lectureVideos;
  final CanvasStudioApi studio;
  final DownloadStore downloads;
  final VideoDownloadStore videoDownloads;
  final ImageCacheStore imageCache;

  static Future<UomoeCore> create({
    required GlobalKey<NavigatorState> navigatorKey,
  }) {
    return _create(createPlatformLoginBrowser(navigatorKey: navigatorKey));
  }

  /// Like [create] for background isolates: no UI, so interactive login
  /// fails with [NeedsLoginException] instead of opening a window.
  static Future<UomoeCore> createHeadless() {
    return _create(const HeadlessLoginBrowser(Service.canvas));
  }

  static Future<UomoeCore> _create(LoginBrowser browser) async {
    final storage = await CoreStorage.open();

    late final CanvasStudioApi studio;

    final canvasOAuthDio = Dio();
    final canvasAuth = CanvasAuth(
      sessions: storage.sessions,
      browser: browser,
      oauth: CanvasOAuthApi(canvasOAuthDio),
      clearServiceData: () async {
        await storage.clearService(Service.canvas);
        studio.clearSessions();
      },
    );

    final canvasDio = Dio(
      BaseOptions(
        baseUrl: canvasApiBaseUrl,
        headers: const {'User-Agent': canvasUserAgent},
      ),
    );
    canvasAuth.attachDio(canvasDio);
    canvasDio.interceptors.addAll([
      canvasAuth.interceptor,
      ErrorMappingInterceptor(Service.canvas),
    ]);

    final canvasUploadBareDio = Dio()
      ..interceptors.add(ErrorMappingInterceptor(Service.canvas));

    final canvas = CanvasClient(
      dio: canvasDio,
      bareDio: canvasUploadBareDio,
      cache: storage.canvasCache,
      downloads: storage.downloads,
      userId: () => canvasAuth.userId,
    );

    final rbConfigDio = Dio()
      ..interceptors.add(ErrorMappingInterceptor(Service.resourceBooker));
    final rbAuth = RbAuth(
      sessions: storage.sessions,
      browser: browser,
      configApi: RbConfigApi(rbConfigDio),
      httpLoginFactory: (jar) => RbHttpLogin(
        dio: Dio(
          BaseOptions(
            followRedirects: false,
            validateStatus: (s) => s != null && s < 500,
          ),
        ),
        jar: jar,
      ),
      clearServiceData: () => storage.clearService(Service.resourceBooker),
    );

    final rbDio = Dio();
    rbAuth.attachDio(rbDio);
    rbDio.interceptors.addAll([
      rbAuth.interceptor,
      ErrorMappingInterceptor(Service.resourceBooker),
    ]);

    final resourceBooker = RbClient(
      RbHttp(dio: rbDio, config: rbAuth.config),
    );

    final lectureVideoDio = Dio(
      BaseOptions(
        baseUrl: 'https://$lectureVideoHost',
        followRedirects: false,
        validateStatus: (s) => s != null && s >= 200 && s < 400,
      ),
    )..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    final lectureVideos = LectureVideoApi(lectureVideoDio);

    final studioDio = Dio(
      BaseOptions(
        baseUrl: 'https://$studioHost',
        followRedirects: false,
        validateStatus: (s) => s != null && s >= 200 && s < 400,
      ),
    )..interceptors.add(ErrorMappingInterceptor(Service.canvas));
    studio = CanvasStudioApi(
      launchUrl: (courseId, toolUrl) => canvas.externalTools.sessionlessLaunchUrl(
        courseId: courseId,
        toolUrl: toolUrl,
      ),
      dio: studioDio,
    );

    await Future.wait([
      canvasAuth.restore(),
      rbAuth.restore(),
    ]);

    return UomoeCore._(
      canvasAuth: canvasAuth,
      resourceBookerAuth: rbAuth,
      canvas: canvas,
      resourceBooker: resourceBooker,
      lectureVideos: lectureVideos,
      studio: studio,
      downloads: storage.downloads,
      videoDownloads: storage.videoDownloads,
      imageCache: storage.imageCache,
    );
  }
}
