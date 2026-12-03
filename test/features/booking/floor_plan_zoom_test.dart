import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan_view.dart';

FloorPlanRoom _box(String name, double l, double t, double r, double b) =>
    FloorPlanRoom(
      label: name,
      name: name,
      outline: [Offset(l, t), Offset(r, t), Offset(r, b), Offset(l, b)],
    );

void main() {
  // Floor 100 × 50 m in a 400 × 200 view: fitted scale 3.36, offset (32, 16).
  final a = _box('A', 10, 10, 20, 20);
  final b = _box('B', 24, 10, 34, 20);
  const aCentre = Offset(32 + 15 * 3.36, 16 + 15 * 3.36);

  Future<List<String>> pump(WidgetTester tester) async {
    final taps = <String>[];
    await tester.binding.setSurfaceSize(const Size(400, 200));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(platform: TargetPlatform.linux),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FloorPlanView(
            floor: FloorPlanFloor(
              key: '10',
              label: '1',
              size: const Size(100, 50),
              rooms: [a, b],
            ),
            stateByResourceId: const {},
            selectedResourceId: null,
            resourceIdByRoom: {a: 'a', b: 'b'},
            onRoomTap: taps.add,
          ),
        ),
      ),
    );
    return taps;
  }

  Future<void> wheelZoomAt(WidgetTester tester, Offset at) async {
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(at));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -400)));
    await tester.pumpAndSettle();
  }

  Finder resetButton() => find.byIcon(Icons.fit_screen_outlined);
  double resetOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(of: resetButton(), matching: find.byType(AnimatedOpacity)),
      )
      .opacity;

  testWidgets('taps still hit the right room after zooming in', (tester) async {
    final taps = await pump(tester);
    await wheelZoomAt(tester, aCentre);
    // Zooming about A's centre keeps A under the same screen point.
    await tester.tapAt(aCentre);
    // 300 px to the right is past the floor's edge in the fitted view, but
    // after zooming in it lands on B (9–19 m right of A's centre).
    await tester.tapAt(aCentre + const Offset(300, 0));
    expect(taps, ['a', 'b']);
  });

  testWidgets('the reset button appears when zoomed and restores the fit', (
    tester,
  ) async {
    await pump(tester);
    expect(resetOpacity(tester), 0);

    await wheelZoomAt(tester, aCentre);
    expect(resetOpacity(tester), 1);

    await tester.tap(resetButton());
    await tester.pumpAndSettle();
    expect(resetOpacity(tester), 0);
  });
}
