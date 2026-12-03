import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/discussions/discussion_detail_page.dart';
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/html/canvas_html.dart';

void main() {
  testWidgets('404 falls back to the list topic instead of an empty page', (
    tester,
  ) async {
    const topic = DiscussionTopic(
      id: 839737,
      title: 'Assignment 1 Discussion',
      messageHtml: '<p>Post your anonymous questions here.</p>',
      anonymousState: 'partial_anonymity',
      htmlUrl: null,
    );

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const DiscussionDetailPage(courseId: 86639, topicId: 839737),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          canvasSessionProvider.overrideWithValue(
            const AsyncData(SessionState.signedIn),
          ),
          canvasAccessTokenProvider.overrideWith((ref) async => null),
          imageCacheStoreProvider.overrideWithValue(
            ImageCacheStore(Directory.systemTemp),
          ),
          canvasImageAccountProvider.overrideWithValue('test'),
          discussionTopicProvider.overrideWith(
            (ref, key) => Stream<StreamSnapshot<DiscussionTopic>>.error(
              const ServerRejectedException(404, 'Not Found'),
            ),
          ),
          discussionThreadProvider.overrideWith(
            (ref, key) => Stream<StreamSnapshot<DiscussionThread>>.error(
              const ServerRejectedException(404, 'Not Found'),
            ),
          ),
          courseDiscussionsFirstPageProvider.overrideWith(
            (ref, courseId) => Stream.value(
              StreamSnapshot<Paged<DiscussionTopic>>(
                data: const Paged(items: [topic]),
                isRefreshing: false,
              ),
            ),
          ),
          courseModulesProvider.overrideWith(
            (ref, courseId) => Stream.value(
              const StreamSnapshot<List<CanvasModule>>(
                data: [],
                isRefreshing: false,
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Assignment 1 Discussion'), findsWidgets);
    expect(find.textContaining('Canvas hides replies'), findsOneWidget);
    expect(find.text('Open in browser'), findsOneWidget);
  });
}
