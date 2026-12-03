import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
@immutable
class BookingColors extends ThemeExtension<BookingColors> {
  const BookingColors({
    required this.bookingFree,
    required this.bookingBusy,
    required this.bookingClosed,
  });

  final Color bookingFree;
  final Color bookingBusy;
  final Color bookingClosed;

  static const light = BookingColors(
    bookingFree: Color(0xFF9CCC65),
    bookingBusy: Color(0xFFBDBDBD),
    bookingClosed: Color(0xFFE0E0E0),
  );

  static const dark = BookingColors(
    bookingFree: Color(0xFF2E7D32),
    bookingBusy: Color(0xFF616161),
    bookingClosed: Color(0xFF424242),
  );

  @override
  BookingColors copyWith({
    Color? bookingFree,
    Color? bookingBusy,
    Color? bookingClosed,
  }) {
    return BookingColors(
      bookingFree: bookingFree ?? this.bookingFree,
      bookingBusy: bookingBusy ?? this.bookingBusy,
      bookingClosed: bookingClosed ?? this.bookingClosed,
    );
  }

  @override
  BookingColors lerp(BookingColors? other, double t) {
    if (other == null) return this;
    return BookingColors(
      bookingFree: Color.lerp(bookingFree, other.bookingFree, t)!,
      bookingBusy: Color.lerp(bookingBusy, other.bookingBusy, t)!,
      bookingClosed: Color.lerp(bookingClosed, other.bookingClosed, t)!,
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
      brightness == Brightness.light
          ? BookingColors.light
          : BookingColors.dark,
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
}) => _buildTheme(
  brightness: Brightness.light,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
  platform: platform ?? defaultTargetPlatform,
);

/// Builds the dark Material 3 [ThemeData] for uomoe.
///
/// [platform] defaults to [defaultTargetPlatform]; tests pass it explicitly.
ThemeData buildDarkTheme({
  FontPref font = FontPref.notoSans,
  SeedColorPref seedColor = SeedColorPref.uomPurple,
  ColorScheme? dynamicColorScheme,
  TargetPlatform? platform,
}) => _buildTheme(
  brightness: Brightness.dark,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
  platform: platform ?? defaultTargetPlatform,
);

/// Converts [ThemePref] to Flutter's [ThemeMode].
ThemeMode themeModeFor(ThemePref pref) => switch (pref) {
  ThemePref.system => ThemeMode.system,
  ThemePref.light => ThemeMode.light,
  ThemePref.dark => ThemeMode.dark,
};
