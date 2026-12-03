import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/discussions/discussion_detail_page.dart';
import 'package:uomoe/features/discussions/discussion_list_page.dart';
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/html/canvas_html.dart';

class _MockCanvasClient extends Mock implements CanvasClient {}

class _MockWebSession extends Mock implements WebSessionApi {}

const _courseId = 86639;
const _topicId = 839737;

const _anonymousTopic = DiscussionTopic(
  id: _topicId,
  title: 'Anonymous Q&A',
  messageHtml: '<p>Ask anonymously.</p>',
  anonymousState: 'partial_anonymity',
  htmlUrl: null,
);

const _ordinaryTopic = DiscussionTopic(
  id: _topicId,
  title: 'Week 1 discussion',
  messageHtml: '<p>Say hello.</p>',
  anonymousState: null,
  htmlUrl: null,
);

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () =>
              context.push('/courses/$_courseId/discussions/$_topicId'),
          child: const Text('open detail'),
        ),
      ),
    );
  }
}

/// Captures the URL passed to `login/session_token` and returns a fake
/// authenticated session URL.
Uri Function() _stubWebSession(_MockCanvasClient client) {
  final session = _MockWebSession();
  Uri? captured;
  when(() => client.webSession).thenReturn(session);
  when(() => session.authenticatedUrl(any())).thenAnswer((invocation) async {
    captured = invocation.positionalArguments.single as Uri;
    return Uri.parse('https://canvas.manchester.ac.uk/session/fake-token');
  });
  return () => captured!;
}

List<dynamic> _baseOverrides(_MockCanvasClient client) => [
  canvasClientProvider.overrideWithValue(client),
  canvasSessionProvider.overrideWithValue(
    const AsyncData(SessionState.signedIn),
  ),
  canvasAccessTokenProvider.overrideWith((ref) async => null),
  imageCacheStoreProvider.overrideWithValue(
    ImageCacheStore(Directory.systemTemp),
  ),
  canvasImageAccountProvider.overrideWithValue('test'),
  courseModulesProvider.overrideWith(
    (ref, courseId) => Stream.value(
      const StreamSnapshot<List<CanvasModule>>(data: [], isRefreshing: false),
    ),
  ),
];

Widget _app(GoRouter router, List<dynamic> overrides) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(Uri.parse('https://canvas.manchester.ac.uk/'));
  });

  testWidgets('tapping an anonymous topic opens the Canvas WebView', (
    tester,
  ) async {
    final client = _MockCanvasClient();
    final target = _stubWebSession(client);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/courses/:cid/discussions',
          builder: (_, state) => DiscussionListPage(
            courseId: int.parse(state.pathParameters['cid']!),
          ),
        ),
        GoRoute(
          path: '/courses/:cid/discussions/:tid',
          builder: (_, _) => const Scaffold(body: Text('NATIVE')),
        ),
        GoRoute(
          path: '/web',
          builder: (_, state) => Scaffold(body: Text('WEB ${state.extra}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    final overrides = _baseOverrides(client)
      ..add(
        courseDiscussionsFirstPageProvider.overrideWith(
          (ref, courseId) => Stream.value(
            const StreamSnapshot<Paged<DiscussionTopic>>(
              data: Paged(items: [_anonymousTopic]),
              isRefreshing: false,
            ),
          ),
        ),
      );

    router.go('/courses/$_courseId/discussions');
    await tester.pumpWidget(_app(router, overrides));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anonymous Q&A'));
    await tester.pumpAndSettle();

    expect(find.textContaining('WEB '), findsOneWidget);
    expect(find.text('NATIVE'), findsNothing);
    final url = target();
    expect(url.path, '/courses/$_courseId/discussion_topics/$_topicId');
    expect(url.queryParameters['embed'], 'true');
  });

  testWidgets('an anonymous 404 replaces the detail page with the WebView', (
    tester,
  ) async {
    final client = _MockCanvasClient();
    final target = _stubWebSession(client);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const _HomePage()),
        GoRoute(
          path: '/courses/:cid/discussions/:tid',
          builder: (_, state) => DiscussionDetailPage(
            courseId: int.parse(state.pathParameters['cid']!),
            topicId: int.parse(state.pathParameters['tid']!),
          ),
        ),
        GoRoute(
          path: '/web',
          builder: (_, state) => Scaffold(body: Text('WEB ${state.extra}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    final overrides = _baseOverrides(client)
      ..addAll([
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
            const StreamSnapshot<Paged<DiscussionTopic>>(
              data: Paged(items: [_anonymousTopic]),
              isRefreshing: false,
            ),
          ),
        ),
      ]);

    await tester.pumpWidget(_app(router, overrides));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open detail'));
    await tester.pumpAndSettle();

    expect(find.textContaining('WEB '), findsOneWidget);
    expect(target().queryParameters['embed'], 'true');

    // The intermediary detail page must not be on the stack.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('open detail'), findsOneWidget);
  });

  testWidgets('a non-anonymous 404 keeps the fallback page', (tester) async {
    final client = _MockCanvasClient();
    _stubWebSession(client);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/courses/:cid/discussions/:tid',
          builder: (_, state) => DiscussionDetailPage(
            courseId: int.parse(state.pathParameters['cid']!),
            topicId: int.parse(state.pathParameters['tid']!),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    final overrides = _baseOverrides(client)
      ..addAll([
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
            const StreamSnapshot<Paged<DiscussionTopic>>(
              data: Paged(items: [_ordinaryTopic]),
              isRefreshing: false,
            ),
          ),
        ),
      ]);

    router.go('/courses/$_courseId/discussions/$_topicId');
    await tester.pumpWidget(_app(router, overrides));
    await tester.pumpAndSettle();

    expect(find.text('Open in Canvas'), findsOneWidget);
    expect(find.textContaining('couldn\'t be loaded'), findsOneWidget);
    expect(find.textContaining('WEB '), findsNothing);
  });
}
