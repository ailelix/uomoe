import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/motion.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/shell/app_shell.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_detail_page.dart';
import 'package:uomoe/features/assignments/assignment_list_page.dart';
import 'package:uomoe/features/assignments/submissions_page.dart';
import 'package:uomoe/features/assignments/submit_page.dart';
import 'package:uomoe/features/booking/booking_home_page.dart';
import 'package:uomoe/features/booking/booking_type_page.dart';
import 'package:uomoe/features/booking/my_bookings_page.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_list_page.dart';
import 'package:uomoe/features/courses/tabs/announcements_tab_page.dart';
import 'package:uomoe/features/courses/tabs/grades_page.dart';
import 'package:uomoe/features/courses/tabs/modules_page.dart';
import 'package:uomoe/features/courses/tabs/page_detail_page.dart';
import 'package:uomoe/features/courses/tabs/pages_page.dart';
import 'package:uomoe/features/courses/tabs/syllabus_page.dart';
import 'package:uomoe/features/discussions/discussion_detail_page.dart';
import 'package:uomoe/features/discussions/discussion_list_page.dart';
import 'package:uomoe/features/discussions/new_discussion_page.dart';
import 'package:uomoe/features/files/file_preview_page.dart';
import 'package:uomoe/features/files/folder_page.dart';
import 'package:uomoe/features/messages/compose_page.dart';
import 'package:uomoe/features/messages/conversation_page.dart';
import 'package:uomoe/features/messages/messages_page.dart';
import 'package:uomoe/features/onboarding/canvas_login_page.dart';
import 'package:uomoe/features/onboarding/disclaimer_page.dart';
import 'package:uomoe/features/onboarding/features_page.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';
import 'package:uomoe/features/settings/about_page.dart';
import 'package:uomoe/features/settings/downloads_page.dart';
import 'package:uomoe/features/settings/manage_courses_page.dart';
import 'package:uomoe/features/settings/resource_booker_settings_page.dart';
import 'package:uomoe/features/settings/settings_page.dart';
import 'package:uomoe/features/todo/todo_page.dart';
import 'package:uomoe/features/video/video_player_page.dart';
import 'package:uomoe/features/video/video_source.dart';
import 'package:uomoe/features/webview/web_page.dart';

/// Root navigator key shared between `UomoeCore.create` (for the login browser)
/// and [GoRouter].
///
/// Overridden in `main.dart` with the key passed to `UomoeCore.create`.
final rootNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

int? _queryInt(GoRouterState state, String name) {
  final raw = state.uri.queryParameters[name];
  return raw == null ? null : int.tryParse(raw);
}

/// Video/studio/media routes embedded in a shell branch so the navigation rail or
/// bottom bar stays visible and Back returns to the opening page.
List<RouteBase> _videoRoutesForBranch(String branchRoot) {
  return [
    GoRoute(
      path: '$branchRoot/video/:videoId',
      builder: (context, state) {
        final videoId = state.pathParameters['videoId'] ?? '';
        return VideoPlayerPage(
          source: videoId.isEmpty ? null : LectureSource(videoId),
          courseId: _queryInt(state, 'course_id'),
          moduleItemId: _queryInt(state, 'module_item_id'),
        );
      },
    ),
    GoRoute(
      path: '$branchRoot/studio/:courseId/:mediaId',
      builder: (context, state) {
        final courseId = int.tryParse(state.pathParameters['courseId'] ?? '');
        final mediaId = state.pathParameters['mediaId'] ?? '';
        if (courseId == null || mediaId.isEmpty) {
          return const VideoPlayerPage(source: null);
        }
        final rawT = state.uri.queryParameters['t'];
        final startSeconds = rawT == null ? null : int.tryParse(rawT);
        final startAt = startSeconds != null && startSeconds > 0
            ? Duration(seconds: startSeconds)
            : Duration.zero;
        return VideoPlayerPage(
          source: StudioSource(
            courseId: courseId,
            mediaId: mediaId,
            startAt: startAt,
          ),
          courseId: courseId,
          moduleItemId: _queryInt(state, 'module_item_id'),
        );
      },
    ),
    GoRoute(
      path: '$branchRoot/media/:fileId',
      builder: (context, state) {
        final fileId = int.tryParse(state.pathParameters['fileId'] ?? '');
        return VideoPlayerPage(
          source: fileId == null || fileId <= 0
              ? null
              : CanvasMediaSource(fileId),
          courseId: _queryInt(state, 'course_id'),
          moduleItemId: _queryInt(state, 'module_item_id'),
        );
      },
    ),
  ];
}

String _legacyVideoRedirect(GoRouterState state) {
  final videoId = state.pathParameters['videoId'] ?? '';
  return Uri(
    path: '/courses/video/$videoId',
    queryParameters: state.uri.queryParameters.isEmpty
        ? null
        : state.uri.queryParameters,
  ).toString();
}

String _legacyStudioRedirect(GoRouterState state) {
  final courseId = state.pathParameters['courseId'] ?? '';
  final mediaId = state.pathParameters['mediaId'] ?? '';
  return Uri(
    path: '/courses/studio/$courseId/$mediaId',
    queryParameters: state.uri.queryParameters.isEmpty
        ? null
        : state.uri.queryParameters,
  ).toString();
}

int? _parseCourseId(GoRouterState state) {
  final rawParam = state.pathParameters['cid'];
  if (rawParam != null) {
    final parsed = int.tryParse(rawParam);
    if (parsed != null) return parsed;
  }
  final segments = state.uri.pathSegments;
  if (segments.length >= 2 && segments[0] == 'courses') {
    return int.tryParse(segments[1]);
  }
  return null;
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Application router registering all routes from spec §5.5 and enforcing
/// startup/onboarding redirects via [startupRedirect].
final routerProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = ref.watch(rootNavigatorKeyProvider);
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen(appSettingsProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(canvasSessionProvider, (_, _) => refreshNotifier.refresh());

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/todo',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final settings = ref.read(appSettingsProvider);
      final sessionAsync = ref.read(canvasSessionProvider);
      final canvasState =
          sessionAsync.whenOrNull(data: (s) => s) ??
          ref.read(canvasAuthProvider).state;

      return startupRedirect(
        location: state.uri.path,
        acceptedDisclaimerVersion: settings.acceptedDisclaimerVersion,
        onboardingCompleted: settings.onboardingCompleted,
        canvasState: canvasState,
        hasOptionalFeatures: optionalFeatures.isNotEmpty,
        bookingEnabled: settings.enabledFeatures.contains(
          kResourceBookerFeatureId,
        ),
      );
    },
    routes: [
      GoRoute(
        path: '/onboarding/disclaimer',
        builder: (context, state) => const DisclaimerPage(),
      ),
      GoRoute(
        path: '/onboarding/canvas',
        builder: (context, state) => const CanvasLoginPage(),
      ),
      GoRoute(
        path: '/onboarding/features',
        builder: (context, state) => const FeaturesPage(),
      ),
      StatefulShellRoute(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        navigatorContainerBuilder: (context, navigationShell, children) =>
            FadeThroughBranchContainer(
              currentIndex: navigationShell.currentIndex,
              children: children,
            ),
        branches: [
          StatefulShellBranch(
            initialLocation: '/todo',
            routes: [
              ..._videoRoutesForBranch('/todo'),
              GoRoute(
                path: '/todo',
                builder: (context, state) => const TodoPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/courses',
            routes: [
              ..._videoRoutesForBranch('/courses'),
              GoRoute(
                path: '/courses',
                builder: (context, state) => const CourseListPage(),
                routes: [
                  ShellRoute(
                    builder: (context, state, child) {
                      final cid = _parseCourseId(state);
                      if (cid == null) return child;
                      return CourseDetailShell(
                        courseId: cid,
                        location: state.uri.path,
                        child: child,
                      );
                    },
                    routes: [
                      GoRoute(
                        path: ':cid',
                        builder: (context, state) => CourseDetailRootPane(
                          courseId: _parseCourseId(state) ?? 0,
                        ),
                        routes: [
                          GoRoute(
                            path: 'modules',
                            builder: (context, state) => ModulesPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                          ),
                          GoRoute(
                            path: 'assignments',
                            builder: (context, state) => AssignmentListPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                            routes: [
                              GoRoute(
                                path: ':aid',
                                builder: (context, state) {
                                  final cid = _parseCourseId(state) ?? 0;
                                  final aid =
                                      int.tryParse(
                                        state.pathParameters['aid'] ?? '',
                                      ) ??
                                      0;
                                  return AssignmentDetailPage(
                                    courseId: cid,
                                    assignmentId: aid,
                                    moduleItemId: _queryInt(
                                      state,
                                      'module_item_id',
                                    ),
                                  );
                                },
                                routes: [
                                  GoRoute(
                                    path: 'submissions',
                                    builder: (context, state) {
                                      final cid = _parseCourseId(state) ?? 0;
                                      final aid =
                                          int.tryParse(
                                            state.pathParameters['aid'] ?? '',
                                          ) ??
                                          0;
                                      return SubmissionsPage(
                                        courseId: cid,
                                        assignmentId: aid,
                                      );
                                    },
                                  ),
                                  GoRoute(
                                    path: 'submit',
                                    builder: (context, state) {
                                      final cid = _parseCourseId(state) ?? 0;
                                      final aid =
                                          int.tryParse(
                                            state.pathParameters['aid'] ?? '',
                                          ) ??
                                          0;
                                      return SubmitPage(
                                        courseId: cid,
                                        assignmentId: aid,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          GoRoute(
                            path: 'discussions',
                            builder: (context, state) => DiscussionListPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                            routes: [
                              GoRoute(
                                path: 'new',
                                builder: (context, state) => NewDiscussionPage(
                                  courseId: _parseCourseId(state) ?? 0,
                                ),
                              ),
                              GoRoute(
                                path: ':tid',
                                builder: (context, state) {
                                  final cid = _parseCourseId(state) ?? 0;
                                  final tid =
                                      int.tryParse(
                                        state.pathParameters['tid'] ?? '',
                                      ) ??
                                      0;
                                  return DiscussionDetailPage(
                                    courseId: cid,
                                    topicId: tid,
                                    moduleItemId: _queryInt(
                                      state,
                                      'module_item_id',
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          GoRoute(
                            path: 'announcements',
                            builder: (context, state) => AnnouncementsTabPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                            routes: [
                              GoRoute(
                                path: ':tid',
                                builder: (context, state) {
                                  final cid = _parseCourseId(state) ?? 0;
                                  final tid =
                                      int.tryParse(
                                        state.pathParameters['tid'] ?? '',
                                      ) ??
                                      0;
                                  return AnnouncementDetailPage(
                                    courseId: cid,
                                    topicId: tid,
                                  );
                                },
                              ),
                            ],
                          ),
                          GoRoute(
                            path: 'pages',
                            builder: (context, state) =>
                                PagesPage(courseId: _parseCourseId(state) ?? 0),
                            routes: [
                              GoRoute(
                                path: ':pageUrl',
                                builder: (context, state) {
                                  final cid = _parseCourseId(state) ?? 0;
                                  final pageUrl =
                                      state.pathParameters['pageUrl'] ?? '';
                                  return PageDetailPage(
                                    courseId: cid,
                                    pageUrl: pageUrl,
                                    moduleItemId: _queryInt(
                                      state,
                                      'module_item_id',
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          GoRoute(
                            path: 'files',
                            builder: (context, state) {
                              final cid = _parseCourseId(state) ?? 0;
                              final rawFolder =
                                  state.uri.queryParameters['folder'];
                              final folderId = rawFolder == null
                                  ? null
                                  : int.tryParse(rawFolder);
                              return FolderPage(
                                courseId: cid,
                                folderId: folderId,
                              );
                            },
                          ),
                          GoRoute(
                            path: 'grades',
                            builder: (context, state) => GradesPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                          ),
                          GoRoute(
                            path: 'syllabus',
                            builder: (context, state) => SyllabusPage(
                              courseId: _parseCourseId(state) ?? 0,
                            ),
                          ),
                          GoRoute(
                            path: 'tabs/:tabId',
                            builder: (context, state) {
                              final cid = _parseCourseId(state) ?? 0;
                              final tabId = state.pathParameters['tabId'] ?? '';
                              return CourseTabLaunchPage(
                                courseId: cid,
                                tabId: tabId,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/messages',
            routes: [
              ..._videoRoutesForBranch('/messages'),
              ShellRoute(
                builder: (context, state, child) =>
                    MessagesShell(location: state.uri.path, child: child),
                routes: [
                  GoRoute(
                    path: '/messages',
                    builder: (context, state) => const MessagesRootPane(),
                    routes: [
                      GoRoute(
                        path: 'conversations/:id',
                        builder: (context, state) {
                          final id =
                              int.tryParse(state.pathParameters['id'] ?? '') ??
                              0;
                          return ConversationPage(conversationId: id);
                        },
                      ),
                      GoRoute(
                        path: 'compose',
                        builder: (context, state) => const ComposePage(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/booking',
            routes: [
              ..._videoRoutesForBranch('/booking'),
              GoRoute(
                path: '/booking',
                builder: (context, state) => const BookingHomePage(),
                routes: [
                  GoRoute(
                    path: 'types/:btId',
                    builder: (context, state) => BookingTypePage(
                      bookingTypeId: state.pathParameters['btId'] ?? '',
                    ),
                  ),
                  GoRoute(
                    path: 'mine',
                    builder: (context, state) => MyBookingsPage(
                      highlightId: state.uri.queryParameters['highlight'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/settings',
            routes: [
              ..._videoRoutesForBranch('/settings'),
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
                routes: [
                  GoRoute(
                    path: 'courses',
                    builder: (context, state) => const ManageCoursesPage(),
                  ),
                  GoRoute(
                    path: 'resource-booker',
                    builder: (context, state) =>
                        const ResourceBookerSettingsPage(),
                  ),
                  GoRoute(
                    path: 'downloads',
                    builder: (context, state) => const DownloadsPage(),
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (context, state) => const AboutPage(),
                  ),
                  GoRoute(
                    path: 'disclaimer',
                    builder: (context, state) =>
                        const DisclaimerPage(readOnly: true),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/files/:fileId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final fileId =
              int.tryParse(state.pathParameters['fileId'] ?? '') ?? 0;
          final extra = state.extra;
          return FilePreviewPage(
            fileId: fileId,
            canvasFile: extra is CanvasFile ? extra : null,
            downloadedFile: extra is DownloadedFile ? extra : null,
            courseId: _queryInt(state, 'course_id'),
            moduleItemId: _queryInt(state, 'module_item_id'),
          );
        },
      ),
      // Legacy top-level paths redirect into the courses branch so existing
      // deep links and old test targets keep resolving.
      GoRoute(
        path: '/video/:videoId',
        redirect: (context, state) => _legacyVideoRedirect(state),
      ),
      GoRoute(
        path: '/studio/:courseId/:mediaId',
        redirect: (context, state) => _legacyStudioRedirect(state),
      ),
      GoRoute(
        path: '/web',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra;
          final url = switch (extra) {
            Uri() => extra,
            String() => Uri.tryParse(extra),
            _ => null,
          };
          return WebPage(url: url);
        },
      ),
    ],
  );

  ref.onDispose(() {
    refreshNotifier.dispose();
    router.dispose();
  });

  return router;
});
