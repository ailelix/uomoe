import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/shell/app_shell.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/features/onboarding/canvas_login_page.dart';
import 'package:uomoe/features/onboarding/disclaimer_page.dart';
import 'package:uomoe/features/onboarding/features_page.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';
import 'package:uomoe/features/settings/about_page.dart';
import 'package:uomoe/features/settings/settings_page.dart';
import 'package:uomoe/features/webview/web_page.dart';

/// Root navigator key shared between `UomoeCore.create` (for the login browser)
/// and [GoRouter].
///
/// Overridden in `main.dart` with the key passed to `UomoeCore.create`.
final rootNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

/// Temporary screen used for routes implemented in Tasks 3+.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(l10n.placeholderComingSoon)),
    );
  }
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
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/todo',
                builder: (context, state) =>
                    PlaceholderPage(AppLocalizations.of(context)!.navTodo),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/courses',
                builder: (context, state) =>
                    PlaceholderPage(AppLocalizations.of(context)!.navCourses),
                routes: [
                  GoRoute(
                    path: ':cid',
                    builder: (context, state) => PlaceholderPage(
                      AppLocalizations.of(context)!.routeCourseDetail,
                    ),
                    routes: [
                      GoRoute(
                        path: 'modules',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeModules,
                        ),
                      ),
                      GoRoute(
                        path: 'assignments',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeAssignments,
                        ),
                        routes: [
                          GoRoute(
                            path: ':aid',
                            builder: (context, state) => PlaceholderPage(
                              AppLocalizations.of(
                                context,
                              )!.routeAssignmentDetail,
                            ),
                            routes: [
                              GoRoute(
                                path: 'submissions',
                                builder: (context, state) => PlaceholderPage(
                                  AppLocalizations.of(
                                    context,
                                  )!.routeSubmissions,
                                ),
                              ),
                              GoRoute(
                                path: 'submit',
                                builder: (context, state) => PlaceholderPage(
                                  AppLocalizations.of(
                                    context,
                                  )!.routeSubmitAssignment,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'discussions',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeDiscussions,
                        ),
                        routes: [
                          GoRoute(
                            path: ':tid',
                            builder: (context, state) => PlaceholderPage(
                              AppLocalizations.of(
                                context,
                              )!.routeDiscussionDetail,
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'announcements',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeAnnouncements,
                        ),
                        routes: [
                          GoRoute(
                            path: ':tid',
                            builder: (context, state) => PlaceholderPage(
                              AppLocalizations.of(
                                context,
                              )!.routeAnnouncementDetail,
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'pages',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routePages,
                        ),
                        routes: [
                          GoRoute(
                            path: ':pageUrl',
                            builder: (context, state) => PlaceholderPage(
                              AppLocalizations.of(context)!.routePageDetail,
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'files',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeFiles,
                        ),
                      ),
                      GoRoute(
                        path: 'grades',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeGrades,
                        ),
                      ),
                      GoRoute(
                        path: 'syllabus',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeSyllabus,
                        ),
                      ),
                      GoRoute(
                        path: 'tabs/:tabId',
                        builder: (context, state) => PlaceholderPage(
                          AppLocalizations.of(context)!.routeCourseTab,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (context, state) =>
                    PlaceholderPage(AppLocalizations.of(context)!.navMessages),
                routes: [
                  GoRoute(
                    path: 'conversations/:id',
                    builder: (context, state) => PlaceholderPage(
                      AppLocalizations.of(context)!.routeConversation,
                    ),
                  ),
                  GoRoute(
                    path: 'compose',
                    builder: (context, state) => PlaceholderPage(
                      AppLocalizations.of(context)!.routeComposeMessage,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
                routes: [
                  GoRoute(
                    path: 'courses',
                    builder: (context, state) => PlaceholderPage(
                      AppLocalizations.of(context)!.routeManageCourses,
                    ),
                  ),
                  GoRoute(
                    path: 'downloads',
                    builder: (context, state) => PlaceholderPage(
                      AppLocalizations.of(context)!.routeDownloads,
                    ),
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
        builder: (context, state) =>
            PlaceholderPage(AppLocalizations.of(context)!.routeFilePreview),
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
