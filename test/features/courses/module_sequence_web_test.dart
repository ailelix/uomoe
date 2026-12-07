import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/web_route.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/webview/web_page.dart';

/// Course 1: Intro (page) → Mentimeter (external URL) → After (page).
const _courseId = 1;
const _intro = 11;
const _menti = 12;
const _after = 13;

final _modules = [
  CanvasModule(
    id: 1,
    name: 'Week 1',
    position: 1,
    items: [
      const ModuleItem(
        id: _intro,
        title: 'Intro',
        type: 'Page',
        pageUrl: 'intro',
      ),
      ModuleItem(
        id: _menti,
        title: 'Mentimeter',
        type: 'ExternalUrl',
        externalUrl: Uri.parse('https://www.menti.com/abc'),
      ),
      const ModuleItem(
        id: _after,
        title: 'After',
        type: 'Page',
        pageUrl: 'after',
      ),
    ],
  ),
];

/// The Linux `/web` placeholder spins while its window opens, so
/// `pumpAndSettle` never settles there: wait out the page transition instead.
Future<void> settleTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  // Linux renders `/web` as a placeholder page (the real web view opens in
  // its own window), which a widget test can build.
  final linux = TargetPlatformVariant.only(TargetPlatform.linux);

  Future<void> pumpApp(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) =>
              const Scaffold(body: Text('modules list')),
        ),
        GoRoute(
          path: '/courses/:courseId/pages/:slug',
          builder: (context, state) => Scaffold(
            body: Text('page ${state.pathParameters['slug']}'),
            bottomNavigationBar: ModuleSequenceBar(
              courseId: _courseId,
              moduleItemId: int.parse(
                state.uri.queryParameters['module_item_id']!,
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/web',
          builder: (context, state) => buildWebRoutePage(state.extra),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseModulesProvider.overrideWith(
            (ref, courseId) => Stream.value(
              StreamSnapshot(data: _modules, isRefreshing: false),
            ),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    unawaited(router.push('/courses/1/pages/intro?module_item_id=$_intro'));
    await tester.pumpAndSettle();
  }

  testWidgets('Next onto an external link replaces the current unit', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Mentimeter'));
    await settleTransition(tester);
    expect(find.byType(WebPage), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    expect(find.text('modules list'), findsOneWidget);
    expect(find.text('page intro'), findsNothing);
  }, variant: linux);

  testWidgets('the external link page offers Next to the unit after it', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Mentimeter'));
    await settleTransition(tester);
    await tester.tap(find.text('After'));
    await tester.pumpAndSettle();

    expect(find.text('page after'), findsOneWidget);
  }, variant: linux);
}
