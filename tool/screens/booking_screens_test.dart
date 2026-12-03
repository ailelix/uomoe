// Renders the booking screens with fake data and the real floor plans so the
// UI can be reviewed as images. Not part of the normal test run.
//
//   flutter test tool/screens/booking_screens_test.dart --update-goldens
//
// Output: tool/screens/out/*.png
@Tags(['screens'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/booking/booking_locations.dart';
import 'package:uomoe/features/booking/booking_providers.dart';
import 'package:uomoe/features/booking/booking_time.dart';
import 'package:uomoe/features/booking/booking_confirm_sheet.dart';
import 'package:uomoe/features/booking/booking_home_page.dart';
import 'package:uomoe/features/booking/booking_type_page.dart';
import 'package:uomoe/features/booking/my_bookings_page.dart';
import 'package:uomoe/features/booking/timeline_view.dart';
import 'package:uomoe/features/settings/resource_booker_settings_page.dart';
import 'package:uomoe/features/settings/settings_page.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan.dart';

const _libraryType = 'c03939fe-7180-4d5a-bb00-f57f19ad8ded';
const _mecdType = 'a0ad7d46-d2f6-428d-aeba-04a0acc03503';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(p).readAsBytesSync())),
    );
  }
  await loader.load();
}

String _flutterRoot() {
  final exe = Platform.resolvedExecutable; // …/bin/cache/dart-sdk/bin/dart
  return File(exe).parent.parent.parent.parent.parent.parent.path;
}

int _hash(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 16777619) & 0xffffffff;
  }
  return h;
}

List<BusyTime> _fakeBusy(String resourceId, LondonDay day) {
  final busy = <BusyTime>[];
  var seed = _hash('$resourceId|${day.year}-${day.month}-${day.day}');
  int next() {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return seed;
  }

  var minute = 8 * 60;
  while (minute < 21 * 60) {
    final len = 30 * (1 + next() % 6);
    if (next() % 100 < 45) {
      busy.add(
        BusyTime(
          kind: BusyTimeKind.booking,
          start: londonToInstant(
            day.year,
            day.month,
            day.day,
            minute ~/ 60,
            minute % 60,
          ),
          durationMinutes: len,
          name: 'someone else',
        ),
      );
    }
    minute += len;
  }
  // Closed before 09:00 like the library template.
  busy.add(
    BusyTime(
      kind: BusyTimeKind.template,
      start: londonToInstant(day.year, day.month, day.day),
      durationMinutes: 9 * 60,
    ),
  );
  return busy;
}

class _FakeRbAuth extends Fake implements RbAuth {
  @override
  Future<bool> get remembersPassword async => true;
}

class _FakeRbClient extends Fake implements RbClient {
  @override
  Future<BookingForm?> bookingForm(String bookingTypeId) async =>
      BookingForm.fromJson(
        (jsonDecode(
          File('test/fixtures/resource_booker/mecd_booking_form.json')
              .readAsStringSync(),
        ) as Map).cast<String, Object?>(),
      );
}

List<Booking> _fakeBookings() {
  final today = LondonDay.of(DateTime.now());
  final d = today.addDays(1);
  Booking b(
    String id,
    String rid,
    String room,
    LondonDay day,
    int h,
    int len, {
    bool cancel = true,
  }) => Booking(
    identity: id,
    reference: 'RB-03122026${id.toUpperCase()}91E8B2',
    name: 'Study',
    status: 'Accepted',
    start: londonToInstant(day.year, day.month, day.day, h),
    end: londonToInstant(day.year, day.month, day.day, h + len),
    canCancel: cancel,
    resources: [BookingResourceRef(identity: rid, name: room)],
  );
  return [
    b(
      'b0',
      'f1417852-db7f-4988-82e7-388922b366f3',
      'Main Library Room 06 Group Study Space',
      today,
      9,
      11,
    ),
    b(
      'b4',
      '09adaf1c-0200-7ebe-f2e2-b73b603b90ac',
      'Nancy Rothwell_3A.036 M&T',
      today,
      9,
      11,
    ),
    b('b1', 'x1', 'Main Library Room 04 Group Study Space', d, 10, 2),
    b(
      'b2',
      'x2',
      'AGLC Room 101 Group Study Space (First Floor)',
      d.addDays(1),
      14,
      1,
    ),
    b(
      'b3',
      'x3',
      'Nancy Rothwell_3A.036 M&T',
      d.addDays(3),
      9,
      3,
      cancel: false,
    ),
  ];
}

void main() {
  late List<FloorPlanBuilding> plans;
  late List<BookingType> types;
  late RbInstitutionSettings settings;
  late Map<String, List<RbResource>> resources;

  setUpAll(() async {
    final root = _flutterRoot();
    await _loadFont('NotoSans', [
      'assets/fonts/NotoSans/NotoSans-Regular.ttf',
      'assets/fonts/NotoSans/NotoSans-Medium.ttf',
      'assets/fonts/NotoSans/NotoSans-SemiBold.ttf',
      'assets/fonts/NotoSans/NotoSans-Bold.ttf',
    ]);
    await _loadFont('Noto Sans CJK SC', [
      '/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc',
    ]);
    await _loadFont('MaterialIcons', [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);

    types = [
      for (final j in jsonDecode(
        File('test/fixtures/resource_booker/booking_types.json')
            .readAsStringSync(),
      ) as List)
        BookingType.fromJson({
          ...(j as Map).cast<String, Object?>(),
          if ((j['Name'] as String).startsWith('MECD')) 'Identity': _mecdType,
        }),
    ];
    settings = RbInstitutionSettings.fromJson(
      (jsonDecode(
        File('test/fixtures/resource_booker/institution_settings.json')
            .readAsStringSync(),
      ) as Map).cast<String, Object?>(),
    );
    final mapping =
        (jsonDecode(File('tool/floor_plans/mapping.json').readAsStringSync())
                as Map)['rooms']
            as List;
    resources = {};
    for (final m in mapping.cast<Map>()) {
      resources
          .putIfAbsent(m['rbBookingTypeId'] as String, () => [])
          .add(
            RbResource(
              identity: m['rbResourceId'] as String,
              name: m['rbName'] as String,
            ),
          );
    }
    // Learning Commons rooms (no floor plan).
    for (var i = 1; i <= 12; i++) {
      final floor = i <= 4 ? 1 : (i <= 8 ? 2 : 3);
      resources[_libraryType]!.add(
        RbResource(
          identity: 'lc-$i',
          name: 'AGLC Room ${floor}0$i Group Study Space',
        ),
      );
    }
  });

  Future<void> shot(
    WidgetTester tester, {
    required String name,
    required String bookingTypeId,
    required Size size,
    Brightness brightness = Brightness.light,
    String locale = 'zh',
    int locationIndex = 0,
    int floorIndex = 0,
    Future<void> Function(WidgetTester)? interact,
    Widget? home,
  }) async {
    await tester.binding.setSurfaceSize(size);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.runAsync(() async {
      plans = await loadFloorPlans(rootBundle);
    });

    final groups = [
      const RbResourceGroup(identity: 'g-ml', name: 'Main Library'),
      RbResourceGroup(
        identity: 'g-lc',
        name: 'Muriel Stott Centre - Main Library Learning Commons',
        resourceIds: [for (var i = 1; i <= 12; i++) 'lc-$i'],
      ),
    ];
    final type = types.firstWhere((t) => t.identity == bookingTypeId);
    final data = BookingTypeData(
      type: type,
      grid: TimeGrid.fromCalendar(type.effectiveCalendar(settings)),
      locations: buildLocations(
        bookingTypeId: bookingTypeId,
        resources: resources[bookingTypeId]!,
        groups: bookingTypeId == _libraryType ? groups : const [],
        plans: plans,
      ),
    );

    // Screens only run under flutter test; the analyzer cannot tell.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'features.enabled': ['resource_booker'],
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        rbSessionProvider.overrideWithValue(
          const AsyncData(SessionState.signedIn),
        ),
        rbClientProvider.overrideWithValue(_FakeRbClient()),
        rbAuthProvider.overrideWithValue(_FakeRbAuth()),
        sharedPreferencesProvider.overrideWithValue(prefs),
        canvasSessionProvider.overrideWithValue(
          const AsyncData(SessionState.signedIn),
        ),
        bookingTypesProvider.overrideWith((ref) async => types),
        myBookingsProvider.overrideWith((ref) async => _fakeBookings()),
        rbInstitutionSettingsProvider.overrideWith((ref) async => settings),
        bookingTypeDataProvider.overrideWith((ref, id) async => data),
        resourceDetailProvider.overrideWith((ref, key) async {
          final cap = 2 + _hash(key.$2) % 11;
          return RbResourceDetail(
            identity: key.$2,
            name: key.$2,
            properties: [RbProperty(name: 'Capacity', value: cap)],
          );
        }),
        roomDayProvider.overrideWith((ref, key) async {
          final (_, rid, day) = key;
          return daySegments(
            busy: _fakeBusy(rid, day),
            grid: data.grid,
            day: day,
            now: DateTime.now(),
          );
        }),
      ],
    );
    addTearDown(container.dispose);
    final sel = container.read(
      bookingSelectionProvider(bookingTypeId).notifier,
    );
    sel.selectLocation(locationIndex);
    if (floorIndex >= 0) sel.selectFloor(floorIndex);

    final theme = brightness == Brightness.light
        ? buildLightTheme(platform: TargetPlatform.linux)
        : buildDarkTheme(platform: TargetPlatform.linux);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              home ?? BookingTypePage(bookingTypeId: bookingTypeId),
        ),
        GoRoute(
          path: '/booking/mine',
          builder: (_, _) => const MyBookingsPage(),
        ),
        GoRoute(
          path: '/settings/resource-booker',
          builder: (_, _) => const ResourceBookerSettingsPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: Locale(locale),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          routerConfig: router,
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (interact != null) await interact(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  const phone = Size(412, 915);
  const desktop = Size(1280, 800);

  Future<void> tapFreeCell(WidgetTester t) async {
    final r = t.getRect(find.byType(TimelineView));
    await t.tapAt(Offset(r.right - 60, r.top + 140));
  }

  Widget confirmHost(String btId) => Consumer(
    builder: (context, ref, _) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () {
            final type = types.firstWhere((t) => t.identity == btId);
            final day = LondonDay.of(DateTime.now()).addDays(1);
            showBookingConfirm(
              context,
              type: type,
              resource: resources[btId]!.first,
              capacity: 10,
              range: TimeRange(
                start: londonToInstant(day.year, day.month, day.day, 14),
                end: londonToInstant(day.year, day.month, day.day, 15, 30),
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    ),
  );

  Future<void> tapOpen(WidgetTester t) async {
    await t.tap(find.text('open'));
  }

  Future<void> tapThirdRowLabel(WidgetTester t) async {
    final r = t.getRect(find.byType(TimelineView));
    await t.tapAt(Offset(r.left + 30, r.top + 45 + 44 * 2 + 22));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
    'mecd phone focus',
    (t) => shot(
      t,
      name: 'mecd_phone_focus',
      bookingTypeId: _mecdType,
      size: phone,
      floorIndex: 1,
      interact: tapThirdRowLabel,
    ),
  );
  testWidgets(
    'library phone selected',
    (t) => shot(
      t,
      name: 'library_phone_selected',
      bookingTypeId: _libraryType,
      size: phone,
      interact: tapFreeCell,
    ),
  );
  testWidgets(
    'home phone',
    (t) => shot(
      t,
      name: 'home_phone',
      bookingTypeId: _libraryType,
      size: phone,
      home: const BookingHomePage(),
    ),
  );
  testWidgets(
    'my bookings phone',
    (t) => shot(
      t,
      name: 'mine_phone',
      bookingTypeId: _libraryType,
      size: phone,
      home: const MyBookingsPage(highlightId: 'b2'),
    ),
  );
  testWidgets(
    'confirm mecd phone',
    (t) => shot(
      t,
      name: 'confirm_mecd_phone',
      bookingTypeId: _mecdType,
      size: phone,
      home: confirmHost(_mecdType),
      interact: tapOpen,
    ),
  );
  testWidgets(
    'confirm library desktop',
    (t) => shot(
      t,
      name: 'confirm_library_desktop',
      bookingTypeId: _libraryType,
      size: desktop,
      home: confirmHost(_libraryType),
      interact: tapOpen,
    ),
  );
  testWidgets(
    'library phone light',
    (t) => shot(
      t,
      name: 'library_phone_light',
      bookingTypeId: _libraryType,
      size: phone,
    ),
  );
  testWidgets(
    'library phone dark',
    (t) => shot(
      t,
      name: 'library_phone_dark',
      bookingTypeId: _libraryType,
      size: phone,
      brightness: Brightness.dark,
    ),
  );
  testWidgets(
    'library desktop',
    (t) => shot(
      t,
      name: 'library_desktop',
      bookingTypeId: _libraryType,
      size: desktop,
    ),
  );
  testWidgets(
    'library learning commons',
    (t) => shot(
      t,
      name: 'library_lc_phone',
      bookingTypeId: _libraryType,
      size: phone,
      locationIndex: 1,
    ),
  );
  testWidgets(
    'mecd phone floor 3',
    (t) => shot(
      t,
      name: 'mecd_phone_f3',
      bookingTypeId: _mecdType,
      size: phone,
      floorIndex: 1,
    ),
  );
  testWidgets(
    'mecd phone default floor',
    (t) => shot(
      t,
      name: 'mecd_phone_default',
      bookingTypeId: _mecdType,
      size: phone,
      floorIndex: -1,
    ),
  );
  testWidgets(
    'mecd phone landscape',
    (t) => shot(
      t,
      name: 'mecd_phone_landscape',
      bookingTypeId: _mecdType,
      size: const Size(915, 412),
      floorIndex: -1,
    ),
  );
  testWidgets(
    'mecd phone dark',
    (t) => shot(
      t,
      name: 'mecd_phone_dark',
      bookingTypeId: _mecdType,
      size: phone,
      floorIndex: 1,
      brightness: Brightness.dark,
    ),
  );
  testWidgets(
    'mecd desktop dark f1',
    (t) => shot(
      t,
      name: 'mecd_desktop_dark_f1',
      bookingTypeId: _mecdType,
      size: desktop,
      floorIndex: -1,
      brightness: Brightness.dark,
    ),
  );
  testWidgets(
    'location menu phone dark',
    (t) => shot(
      t,
      name: 'location_menu_dark',
      bookingTypeId: _libraryType,
      size: phone,
      brightness: Brightness.dark,
      interact: (t) async {
        await t.tap(find.byIcon(Icons.arrow_drop_down));
        await t.pump(const Duration(milliseconds: 400));
      },
    ),
  );
  testWidgets(
    'mecd phone zoomed',
    (t) => shot(
      t,
      name: 'mecd_phone_zoomed',
      bookingTypeId: _mecdType,
      size: phone,
      floorIndex: -1,
      interact: (t) async {
        final pointer = TestPointer(1, PointerDeviceKind.mouse);
        await t.sendEventToBinding(pointer.hover(const Offset(200, 330)));
        await t.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    'settings phone dark',
    (t) => shot(
      t,
      name: 'settings_dark',
      bookingTypeId: _libraryType,
      size: phone,
      brightness: Brightness.dark,
      home: const SettingsPage(),
    ),
  );
  testWidgets(
    'rb settings phone dark',
    (t) => shot(
      t,
      name: 'rb_settings_dark',
      bookingTypeId: _libraryType,
      size: phone,
      brightness: Brightness.dark,
      home: const ResourceBookerSettingsPage(),
    ),
  );
  testWidgets(
    'mecd desktop',
    (t) => shot(
      t,
      name: 'mecd_desktop',
      bookingTypeId: _mecdType,
      size: desktop,
      floorIndex: 1,
    ),
  );
}
