import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/motion.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';

double _uniformRadius(OutlinedBorder border, {Size size = const Size(120, 40)}) {
  if (border is StadiumBorder) {
    return size.shortestSide / 2;
  }
  if (border is RoundedRectangleBorder) {
    final resolved = border.borderRadius.resolve(TextDirection.ltr);
    return resolved.topLeft.x;
  }
  throw ArgumentError('Unexpected border type: $border');
}

void main() {
  group('SpringCurve', () {
    for (final entry in {
      'standardDefaultSpatial': Springs.standardDefaultSpatial,
      'standardFastSpatial': Springs.standardFastSpatial,
      'standardSlowSpatial': Springs.standardSlowSpatial,
      'standardDefaultEffects': Springs.standardDefaultEffects,
      'standardFastEffects': Springs.standardFastEffects,
      'standardSlowEffects': Springs.standardSlowEffects,
    }.entries) {
      test('${entry.key} starts at 0, ends at 1, and is monotonic', () {
        final curve = SpringCurve(entry.value);

        expect(curve.duration, greaterThan(Duration.zero));
        expect(curve.duration, lessThan(const Duration(seconds: 2)));
        expect(curve.transform(0.0), 0.0);
        expect(curve.transform(1.0), 1.0);

        var prev = 0.0;
        const steps = 1000;
        for (var i = 0; i <= steps; i++) {
          final t = i / steps;
          final value = curve.transform(t);
          expect(value, inInclusiveRange(0.0, 1.0));
          expect(
            value,
            greaterThanOrEqualTo(prev),
            reason: '${entry.key} bounced backward at t=$t: $value < $prev',
          );
          prev = value;
        }
      });
    }
  });

  group('PageTransitionsTheme', () {
    test('uses M3ePageTransitionsBuilder on every TargetPlatform', () {
      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        for (final platform in TargetPlatform.values) {
          expect(
            theme.pageTransitionsTheme.builders[platform],
            isA<M3ePageTransitionsBuilder>(),
            reason: 'Expected M3ePageTransitionsBuilder for $platform',
          );
        }
      }
    });

    test('switches to ReducedMotionPageTransitionsBuilder when reduceMotion is true', () {
      for (final theme in [
        buildLightTheme(reduceMotion: true),
        buildDarkTheme(reduceMotion: true),
      ]) {
        for (final platform in TargetPlatform.values) {
          expect(
            theme.pageTransitionsTheme.builders[platform],
            isA<ReducedMotionPageTransitionsBuilder>(),
            reason: 'Expected ReducedMotionPageTransitionsBuilder for $platform',
          );
        }
      }
      expect(
        const ReducedMotionPageTransitionsBuilder().transitionDuration,
        const Duration(milliseconds: 100),
      );
    });

    testWidgets('M3ePageTransitionsBuilder mirrors SlideTransition in RTL', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(platform: TargetPlatform.android),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('Second')),
                  ),
                );
              },
              child: const Text('Push'),
            ),
          ),
          navigatorKey: navKey,
        ),
      );

      await tester.tap(find.text('Push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final slides = tester.widgetList<SlideTransition>(
        find.byType(SlideTransition),
      );
      expect(slides, isNotEmpty);
      expect(
        slides.every((s) => s.textDirection == TextDirection.rtl),
        isTrue,
      );

      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('UomoeApp activates reduced motion when platform disableAnimations is true', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      SharedPreferences.setMockInitialValues({
        'disclaimer.acceptedVersion': currentDisclaimerVersion,
        'onboarding.completed': true,
        'appearance.reduceMotion': false,
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            canvasSessionProvider.overrideWithValue(
              const AsyncData(SessionState.signedIn),
            ),
          ],
          child: const UomoeApp(),
        ),
      );
      await tester.pumpAndSettle();

      final theme = Theme.of(tester.element(find.byType(Scaffold).first));
      expect(theme.extension<AppMotionTheme>()?.reduceMotion, isTrue);
      expect(
        theme.pageTransitionsTheme.builders[TargetPlatform.linux],
        isA<ReducedMotionPageTransitionsBuilder>(),
      );
    });
  });

  group('Button shape morphing', () {
    const rest = <WidgetState>{};
    const hovered = <WidgetState>{WidgetState.hovered};
    const focused = <WidgetState>{WidgetState.focused};
    const pressed = <WidgetState>{WidgetState.pressed};
    const hoveredAndPressed = <WidgetState>{
      WidgetState.hovered,
      WidgetState.pressed,
    };
    const disabled = <WidgetState>{WidgetState.disabled};
    const disabledHoveredPressed = <WidgetState>{
      WidgetState.disabled,
      WidgetState.hovered,
      WidgetState.pressed,
    };

    test('40dp pill buttons, IconButton, and SegmentedButton match spec §5.4', () {
      final theme = buildLightTheme();
      final styles = <String, ButtonStyle?>{
        'FilledButton': theme.filledButtonTheme.style,
        'OutlinedButton': theme.outlinedButtonTheme.style,
        'TextButton': theme.textButtonTheme.style,
        'ElevatedButton': theme.elevatedButtonTheme.style,
        'IconButton': theme.iconButtonTheme.style,
        'SegmentedButton': theme.segmentedButtonTheme.style,
      };

      for (final entry in styles.entries) {
        final style = entry.value!;
        expect(
          style.animationDuration,
          const Duration(milliseconds: 200),
          reason: entry.key,
        );
        final shape = style.shape!;

        expect(_uniformRadius(shape.resolve(rest)!), 20.0, reason: entry.key);
        expect(_uniformRadius(shape.resolve(hovered)!), 14.0, reason: entry.key);
        expect(_uniformRadius(shape.resolve(focused)!), 14.0, reason: entry.key);
        expect(_uniformRadius(shape.resolve(pressed)!), 10.0, reason: entry.key);
        expect(
          _uniformRadius(shape.resolve(hoveredAndPressed)!),
          10.0,
          reason: entry.key,
        );
        expect(_uniformRadius(shape.resolve(disabled)!), 20.0, reason: entry.key);
        expect(
          _uniformRadius(shape.resolve(disabledHoveredPressed)!),
          20.0,
          reason: entry.key,
        );
      }
    });

    test('FloatingActionButton matches 16 -> 12 -> 8 in spec §5.4', () {
      final theme = buildLightTheme();
      final fabShape =
          theme.floatingActionButtonTheme.shape!
              as WidgetStateProperty<OutlinedBorder?>;

      expect(_uniformRadius(fabShape.resolve(rest)!), 16.0);
      expect(_uniformRadius(fabShape.resolve(hovered)!), 12.0);
      expect(_uniformRadius(fabShape.resolve(focused)!), 12.0);
      expect(_uniformRadius(fabShape.resolve(pressed)!), 8.0);
      expect(_uniformRadius(fabShape.resolve(hoveredAndPressed)!), 8.0);
      expect(_uniformRadius(fabShape.resolve(disabled)!), 16.0);
      expect(_uniformRadius(fabShape.resolve(disabledHoveredPressed)!), 16.0);
    });

    test('reduceMotion keeps button corner radius constant across all states', () {
      final theme = buildLightTheme(reduceMotion: true);
      final styles = <ButtonStyle?>[
        theme.filledButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.textButtonTheme.style,
        theme.elevatedButtonTheme.style,
        theme.iconButtonTheme.style,
        theme.segmentedButtonTheme.style,
      ];

      for (final style in styles) {
        final shape = style!.shape!;
        final normal = shape.resolve(rest);
        expect(shape.resolve(hovered), normal);
        expect(shape.resolve(focused), normal);
        expect(shape.resolve(pressed), normal);
        expect(shape.resolve(disabled), normal);
      }

      final fabShape =
          theme.floatingActionButtonTheme.shape!
              as WidgetStateProperty<OutlinedBorder?>;
      final normalFab = fabShape.resolve(rest);
      expect(fabShape.resolve(hovered), normalFab);
      expect(fabShape.resolve(focused), normalFab);
      expect(fabShape.resolve(pressed), normalFab);
      expect(fabShape.resolve(disabled), normalFab);
    });
  });

  group('FadeThroughBranchContainer', () {
    testWidgets('preserves branch scroll state across tab switches and fades through', (
      tester,
    ) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      late StatefulNavigationShell capturedShell;
      final router = GoRouter(
        initialLocation: '/a',
        routes: [
          StatefulShellRoute(
            builder: (context, state, navigationShell) {
              capturedShell = navigationShell;
              return Scaffold(body: navigationShell);
            },
            navigatorContainerBuilder: (context, navigationShell, children) =>
                FadeThroughBranchContainer(
                  currentIndex: navigationShell.currentIndex,
                  children: children,
                ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/a',
                    builder: (context, state) => ListView.builder(
                      controller: scrollController,
                      itemCount: 50,
                      itemExtent: 60,
                      itemBuilder: (context, index) => Text('A-$index'),
                    ),
                    routes: [
                      GoRoute(
                        path: 'sub',
                        builder: (context, state) => const Text('A-sub'),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/b',
                    builder: (context, state) => const Center(child: Text('Tab B')),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      scrollController.jumpTo(300.0);
      await tester.pump();
      expect(scrollController.offset, 300.0);

      // Switch to branch B: verify fade-through runs (~300ms, scale 0.92 -> 1.0).
      capturedShell.goBranch(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      final scalesMid = tester
          .widgetList<ScaleTransition>(find.byType(ScaleTransition))
          .map((s) => s.scale.value)
          .toList();
      expect(scalesMid.any((v) => v >= 0.92 && v < 1.0), isTrue);

      await tester.pumpAndSettle();
      expect(find.text('Tab B'), findsOneWidget);

      // Switch back to branch A: scroll offset must still be 300.0.
      capturedShell.goBranch(0);
      await tester.pumpAndSettle();
      expect(scrollController.offset, 300.0);

      // Push subroute in branch A, then re-tap branch A with initialLocation:
      // should pop back to /a without fade-through scale animation.
      router.go('/a/sub');
      await tester.pumpAndSettle();
      expect(find.text('A-sub'), findsOneWidget);

      capturedShell.goBranch(0, initialLocation: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester
            .widgetList<ScaleTransition>(
              find.descendant(
                of: find.byType(FadeThroughBranchContainer),
                matching: find.byType(ScaleTransition),
              ),
            )
            .map((s) => s.scale.value)
            .toList(),
        everyElement(1.0),
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 300.0);
    });

    testWidgets('uses 100ms pure fade without scale when reduceMotion is true', (
      tester,
    ) async {
      late StatefulNavigationShell capturedShell;
      final router = GoRouter(
        initialLocation: '/a',
        routes: [
          StatefulShellRoute(
            builder: (context, state, navigationShell) {
              capturedShell = navigationShell;
              return Scaffold(body: navigationShell);
            },
            navigatorContainerBuilder: (context, navigationShell, children) =>
                FadeThroughBranchContainer(
                  currentIndex: navigationShell.currentIndex,
                  children: children,
                ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/a',
                    builder: (context, state) => const Text('Tab A'),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/b',
                    builder: (context, state) => const Text('Tab B'),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          theme: buildLightTheme(reduceMotion: true),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      capturedShell.goBranch(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        tester
            .widgetList<ScaleTransition>(
              find.descendant(
                of: find.byType(FadeThroughBranchContainer),
                matching: find.byType(ScaleTransition),
              ),
            )
            .map((s) => s.scale.value)
            .toList(),
        everyElement(1.0),
      );

      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Tab B'), findsOneWidget);
    });
  });
}
