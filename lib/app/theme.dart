import 'dart:math' as math;

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'settings/app_settings.dart';

/// University of Manchester purple seed color (spec §6.11).
const Color uomoeSeedColor = Color(0xFF660099);

/// Bundled font family registered in `pubspec.yaml`.
const String notoSansFontFamily = 'NotoSans';

const List<String> _linuxCjkFontFallback = [
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'WenQuanYi Micro Hei',
  'Droid Sans Fallback',
];

/// Booking-specific colours that are not part of [ColorScheme].
///
/// Built from the active [ColorScheme] (see [BookingColors.fromScheme]): the
/// green / blue / orange status colours are nudged towards the theme's
/// primary hue and toned for the brightness, so they sit well on both light
/// and dark surfaces and with any seed or wallpaper colour.
@immutable
class BookingColors extends ThemeExtension<BookingColors> {
  const BookingColors({
    required this.bookingFree,
    required this.bookingBusy,
    required this.bookingMine,
    required this.bookingClosed,
    required this.bookingNow,
  });

  /// Free for the selected time.
  final Color bookingFree;

  /// Booked by someone else.
  final Color bookingBusy;

  /// Booked by the student.
  final Color bookingMine;

  /// Outside opening hours (drawn hatched on the timeline).
  final Color bookingClosed;

  /// The "now" marker on the timeline.
  final Color bookingNow;

  static const Color _green = Color(0xFF2E9E62);
  static const Color _orange = Color(0xFFEA6A1F);
  static const Color _blue = Color(0xFF1E88E5);

  /// Turns [base]'s hue at most [maxDegrees] towards [target]'s: enough to
  /// sit with the theme, little enough that green, orange and blue stay
  /// clearly themselves (a full harmonisation pulls blue into the purple
  /// selection colour).
  static double _hueToward(Color base, Color target, double maxDegrees) {
    final from = HSLColor.fromColor(base).hue;
    final to = HSLColor.fromColor(target).hue;
    final diff = ((to - from + 540) % 360) - 180;
    return (from + diff.clamp(-maxDegrees, maxDegrees)) % 360;
  }

  factory BookingColors.fromScheme(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    Color tone(Color base, {required double light, required double darkL}) {
      final hsl = HSLColor.fromColor(base);
      return HSLColor.fromAHSL(
        1,
        _hueToward(base, scheme.primary, 6),
        math.min(hsl.saturation, dark ? 0.55 : 0.68),
        dark ? darkL : light,
      ).toColor();
    }

    return BookingColors(
      bookingFree: tone(_green, light: 0.47, darkL: 0.42),
      bookingBusy: tone(_orange, light: 0.58, darkL: 0.5),
      bookingMine: tone(_blue, light: 0.55, darkL: 0.56),
      bookingClosed: dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerHighest,
      bookingNow: scheme.tertiary,
    );
  }

  static final light = BookingColors.fromScheme(
    ColorScheme.fromSeed(seedColor: const Color(0xFF660099)),
  );

  static final dark = BookingColors.fromScheme(
    ColorScheme.fromSeed(
      seedColor: const Color(0xFF660099),
      brightness: Brightness.dark,
    ),
  );

  @override
  BookingColors copyWith({
    Color? bookingFree,
    Color? bookingBusy,
    Color? bookingMine,
    Color? bookingClosed,
    Color? bookingNow,
  }) {
    return BookingColors(
      bookingFree: bookingFree ?? this.bookingFree,
      bookingBusy: bookingBusy ?? this.bookingBusy,
      bookingMine: bookingMine ?? this.bookingMine,
      bookingClosed: bookingClosed ?? this.bookingClosed,
      bookingNow: bookingNow ?? this.bookingNow,
    );
  }

  @override
  BookingColors lerp(BookingColors? other, double t) {
    if (other == null) return this;
    return BookingColors(
      bookingFree: Color.lerp(bookingFree, other.bookingFree, t)!,
      bookingBusy: Color.lerp(bookingBusy, other.bookingBusy, t)!,
      bookingMine: Color.lerp(bookingMine, other.bookingMine, t)!,
      bookingClosed: Color.lerp(bookingClosed, other.bookingClosed, t)!,
      bookingNow: Color.lerp(bookingNow, other.bookingNow, t)!,
    );
  }
}

/// Light and dark [ColorScheme]s derived from Android 12+ wallpaper dynamic
/// colour (core palette).
@immutable
class DynamicColorSchemes {
  const DynamicColorSchemes({required this.light, required this.dark});

  final ColorScheme light;
  final ColorScheme dark;
}

/// Provides Android 12+ dynamic wallpaper colour schemes when available at
/// runtime, or `null` when unsupported.
///
/// Overridden in `main.dart` with the result of [loadDynamicColorSchemes].
final dynamicColorSchemesProvider = Provider<DynamicColorSchemes?>(
  (ref) => null,
);

/// Queries Android 12+ wallpaper core palette via [DynamicColorPlugin].
///
/// Returns `null` on non-Android platforms, pre-Android 12 devices, or if the
/// platform channel fails.
Future<DynamicColorSchemes?> loadDynamicColorSchemes() async {
  try {
    final corePalette = await DynamicColorPlugin.getCorePalette();
    if (corePalette == null) return null;
    return DynamicColorSchemes(
      light: corePalette.toColorScheme(brightness: Brightness.light),
      dark: corePalette.toColorScheme(brightness: Brightness.dark),
    );
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// Whether [platform] uses the slightly larger desktop body text.
bool isDesktopTextPlatform(TargetPlatform platform) => switch (platform) {
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => true,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => false,
};

/// Bumps body and label text by 1 logical pixel on desktop, and the smallest
/// body text ([TextTheme.bodySmall]) by 2 so captions stay readable.
///
/// Titles and headlines are unchanged; web and mobile keep [base].
TextTheme textThemeForPlatform(
  TextTheme base, {
  required TargetPlatform platform,
  bool isWeb = kIsWeb,
}) {
  if (isWeb || !isDesktopTextPlatform(platform)) return base;

  TextStyle? bump(TextStyle? style, [double by = 1]) {
    final size = style?.fontSize;
    if (style == null || size == null) return style;
    return style.copyWith(fontSize: size + by);
  }

  return base.copyWith(
    bodyLarge: bump(base.bodyLarge),
    bodyMedium: bump(base.bodyMedium),
    bodySmall: bump(base.bodySmall, 2),
    labelLarge: bump(base.labelLarge),
    labelMedium: bump(base.labelMedium),
  );
}

/// Returns the static seed [Color] for [pref], or `null` for
/// [SeedColorPref.dynamic].
Color? seedColorOf(SeedColorPref pref) => switch (pref) {
  SeedColorPref.uomPurple => uomoeSeedColor,
  SeedColorPref.blue => const Color(0xFF1976D2),
  SeedColorPref.teal => const Color(0xFF00796B),
  SeedColorPref.green => const Color(0xFF2E7D32),
  SeedColorPref.orange => const Color(0xFFE65100),
  SeedColorPref.red => const Color(0xFFC62828),
  SeedColorPref.pink => const Color(0xFFC2185B),
  // Hue is irrelevant: the monochrome variant drops all chroma.
  SeedColorPref.mono => const Color(0xFF808080),
  SeedColorPref.dynamic => null,
};

/// Maps [FontPref] to the `ThemeData.fontFamily` value (`'NotoSans'` or `null`).
String? fontFamilyFor(FontPref pref) => switch (pref) {
  FontPref.notoSans => notoSansFontFamily,
  FontPref.system => null,
};

/// Replaces seed-tinted surface and outline colours with neutral greys while
/// preserving the scheme's accent colours.
///
/// Elevated surfaces are also untinted (`surfaceTint` transparent) so app bars
/// and cards stay neutral instead of picking up the primary colour.
ColorScheme neutralizeSurfaces(ColorScheme s) {
  final isDark = s.brightness == Brightness.dark;
  return s.copyWith(
    surface: isDark ? const Color(0xFF121212) : const Color(0xFFFFFFFF),
    surfaceBright: isDark ? const Color(0xFF383838) : const Color(0xFFFFFFFF),
    surfaceDim: isDark ? const Color(0xFF121212) : const Color(0xFFE0E0E0),
    surfaceContainerLowest: isDark
        ? const Color(0xFF0D0D0D)
        : const Color(0xFFFFFFFF),
    surfaceContainerLow: isDark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFFF7F7F7),
    surfaceContainer: isDark
        ? const Color(0xFF1E1E1E)
        : const Color(0xFFF2F2F2),
    surfaceContainerHigh: isDark
        ? const Color(0xFF282828)
        : const Color(0xFFECECEC),
    surfaceContainerHighest: isDark
        ? const Color(0xFF333333)
        : const Color(0xFFE6E6E6),
    onSurface: isDark ? const Color(0xFFE6E6E6) : const Color(0xFF1C1C1C),
    onSurfaceVariant: isDark
        ? const Color(0xFFC4C4C4)
        : const Color(0xFF474747),
    outline: isDark ? const Color(0xFF8E8E8E) : const Color(0xFF777777),
    outlineVariant: isDark ? const Color(0xFF444444) : const Color(0xFFC7C7C7),
    inverseSurface: isDark ? const Color(0xFFE6E6E6) : const Color(0xFF303030),
    onInverseSurface: isDark
        ? const Color(0xFF303030)
        : const Color(0xFFF2F2F2),
    surfaceTint: Colors.transparent,
  );
}

/// Resolves the effective [ColorScheme] for [brightness] and [seedColor].
///
/// If [seedColor] is [SeedColorPref.dynamic] and [dynamicColorScheme] is `null`
/// (unavailable at runtime), falls back to [uomoeSeedColor]. Seeded and dynamic
/// schemes both have their surfaces neutralized via [neutralizeSurfaces].
ColorScheme colorSchemeFor({
  required Brightness brightness,
  required SeedColorPref seedColor,
  ColorScheme? dynamicColorScheme,
}) {
  if (seedColor == SeedColorPref.dynamic && dynamicColorScheme != null) {
    return neutralizeSurfaces(dynamicColorScheme);
  }
  final seed = seedColorOf(seedColor) ?? uomoeSeedColor;
  return neutralizeSurfaces(
    ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: seedColor == SeedColorPref.mono
          ? DynamicSchemeVariant.monochrome
          : DynamicSchemeVariant.tonalSpot,
    ),
  );
}

ThemeData _buildTheme({
  required Brightness brightness,
  required FontPref font,
  required SeedColorPref seedColor,
  ColorScheme? dynamicColorScheme,
  required TargetPlatform platform,
  required bool reduceMotion,
}) {
  final colorScheme = colorSchemeFor(
    brightness: brightness,
    seedColor: seedColor,
    dynamicColorScheme: dynamicColorScheme,
  );
  final typography = Typography.material2021(
    platform: platform,
    colorScheme: colorScheme,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    // No ink ripple on taps; the pressed/hover state layer still gives
    // feedback.
    splashFactory: NoSplash.splashFactory,
    pageTransitionsTheme: buildPageTransitionsTheme(reduceMotion: reduceMotion),
    filledButtonTheme: buildFilledButtonTheme(reduceMotion: reduceMotion),
    outlinedButtonTheme: buildOutlinedButtonTheme(reduceMotion: reduceMotion),
    textButtonTheme: buildTextButtonTheme(reduceMotion: reduceMotion),
    elevatedButtonTheme: buildElevatedButtonTheme(reduceMotion: reduceMotion),
    iconButtonTheme: buildIconButtonTheme(reduceMotion: reduceMotion),
    floatingActionButtonTheme: buildFloatingActionButtonTheme(
      reduceMotion: reduceMotion,
    ),
    segmentedButtonTheme: buildSegmentedButtonTheme(
      reduceMotion: reduceMotion,
    ),
    typography: Typography.material2021(
      platform: platform,
      colorScheme: colorScheme,
      englishLike: textThemeForPlatform(
        typography.englishLike,
        platform: platform,
      ),
      dense: textThemeForPlatform(typography.dense, platform: platform),
      tall: textThemeForPlatform(typography.tall, platform: platform),
    ),
    fontFamily: fontFamilyFor(font),
    fontFamilyFallback: platform == TargetPlatform.linux
        ? _linuxCjkFontFallback
        : null,
    extensions: [
      BookingColors.fromScheme(colorScheme),
      AppMotionTheme(reduceMotion: reduceMotion),
    ],
  );
}

/// Builds the light Material 3 [ThemeData] for uomoe.
///
/// [platform] defaults to [defaultTargetPlatform]; tests pass it explicitly.
ThemeData buildLightTheme({
  FontPref font = FontPref.notoSans,
  SeedColorPref seedColor = SeedColorPref.uomPurple,
  ColorScheme? dynamicColorScheme,
  TargetPlatform? platform,
  bool reduceMotion = false,
}) => _buildTheme(
  brightness: Brightness.light,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
  platform: platform ?? defaultTargetPlatform,
  reduceMotion: reduceMotion,
);

/// Builds the dark Material 3 [ThemeData] for uomoe.
///
/// [platform] defaults to [defaultTargetPlatform]; tests pass it explicitly.
ThemeData buildDarkTheme({
  FontPref font = FontPref.notoSans,
  SeedColorPref seedColor = SeedColorPref.uomPurple,
  ColorScheme? dynamicColorScheme,
  TargetPlatform? platform,
  bool reduceMotion = false,
}) => _buildTheme(
  brightness: Brightness.dark,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
  platform: platform ?? defaultTargetPlatform,
  reduceMotion: reduceMotion,
);

/// Converts [ThemePref] to Flutter's [ThemeMode].
ThemeMode themeModeFor(ThemePref pref) => switch (pref) {
  ThemePref.system => ThemeMode.system,
  ThemePref.light => ThemeMode.light,
  ThemePref.dark => ThemeMode.dark,
};
