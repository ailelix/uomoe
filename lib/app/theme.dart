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
  SeedColorPref.dynamic => null,
};

/// Maps [FontPref] to the `ThemeData.fontFamily` value (`'NotoSans'` or `null`).
String? fontFamilyFor(FontPref pref) => switch (pref) {
  FontPref.notoSans => notoSansFontFamily,
  FontPref.system => null,
};

/// Resolves the effective [ColorScheme] for [brightness] and [seedColor].
///
/// If [seedColor] is [SeedColorPref.dynamic] and [dynamicColorScheme] is `null`
/// (unavailable at runtime), falls back to [uomoeSeedColor].
ColorScheme colorSchemeFor({
  required Brightness brightness,
  required SeedColorPref seedColor,
  ColorScheme? dynamicColorScheme,
}) {
  if (seedColor == SeedColorPref.dynamic && dynamicColorScheme != null) {
    return dynamicColorScheme;
  }
  final seed = seedColorOf(seedColor) ?? uomoeSeedColor;
  return ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
}

ThemeData _buildTheme({
  required Brightness brightness,
  required FontPref font,
  required SeedColorPref seedColor,
  ColorScheme? dynamicColorScheme,
}) {
  final colorScheme = colorSchemeFor(
    brightness: brightness,
    seedColor: seedColor,
    dynamicColorScheme: dynamicColorScheme,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    fontFamily: fontFamilyFor(font),
    fontFamilyFallback: defaultTargetPlatform == TargetPlatform.linux
        ? _linuxCjkFontFallback
        : null,
  );
}

/// Builds the light Material 3 [ThemeData] for uomoe.
ThemeData buildLightTheme({
  FontPref font = FontPref.notoSans,
  SeedColorPref seedColor = SeedColorPref.uomPurple,
  ColorScheme? dynamicColorScheme,
}) => _buildTheme(
  brightness: Brightness.light,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
);

/// Builds the dark Material 3 [ThemeData] for uomoe.
ThemeData buildDarkTheme({
  FontPref font = FontPref.notoSans,
  SeedColorPref seedColor = SeedColorPref.uomPurple,
  ColorScheme? dynamicColorScheme,
}) => _buildTheme(
  brightness: Brightness.dark,
  font: font,
  seedColor: seedColor,
  dynamicColorScheme: dynamicColorScheme,
);

/// Converts [ThemePref] to Flutter's [ThemeMode].
ThemeMode themeModeFor(ThemePref pref) => switch (pref) {
  ThemePref.system => ThemeMode.system,
  ThemePref.light => ThemeMode.light,
  ThemePref.dark => ThemeMode.dark,
};
