import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'settings/app_settings.dart';

/// University of Manchester purple seed color (spec §6.11).
const Color uomoeSeedColor = Color(0xFF660099);

const List<String> _linuxCjkFontFallback = [
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'WenQuanYi Micro Hei',
  'Droid Sans Fallback',
];

ThemeData _buildTheme(Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: uomoeSeedColor,
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    fontFamilyFallback: defaultTargetPlatform == TargetPlatform.linux
        ? _linuxCjkFontFallback
        : null,
  );
}

/// Builds the light Material 3 [ThemeData] for uomoe.
ThemeData buildLightTheme() => _buildTheme(Brightness.light);

/// Builds the dark Material 3 [ThemeData] for uomoe.
ThemeData buildDarkTheme() => _buildTheme(Brightness.dark);

/// Converts [ThemePref] to Flutter's [ThemeMode].
ThemeMode themeModeFor(ThemePref pref) => switch (pref) {
  ThemePref.system => ThemeMode.system,
  ThemePref.light => ThemeMode.light,
  ThemePref.dark => ThemeMode.dark,
};
