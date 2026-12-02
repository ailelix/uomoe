import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/theme.dart';

void main() {
  group('Scale clamping and snapping', () {
    test('clampTextScale clamps to [0.5, 1.5] and snaps to 0.05', () {
      expect(clampTextScale(0.42), 0.5);
      expect(clampTextScale(0.5), 0.5);
      expect(clampTextScale(1.0), 1.0);
      expect(clampTextScale(1.15), 1.15);
      expect(clampTextScale(1.234), 1.25);
      expect(clampTextScale(1.224), 1.2);
      expect(clampTextScale(2.0), 1.5);
      expect(clampTextScale(double.nan), 1.0);
    });

    test('clampUiScale clamps to [0.75, 1.5] and snaps to 0.05', () {
      expect(clampUiScale(0.7), 0.75);
      expect(clampUiScale(0.75), 0.75);
      expect(clampUiScale(1.0), 1.0);
      expect(clampUiScale(1.15), 1.15);
      expect(clampUiScale(1.234), 1.25);
      expect(clampUiScale(2), 1.5);
      expect(clampUiScale(double.nan), 1.0);
    });
  });

  group('Appearance settings persistence', () {
    test('defaults are notoSans, 1.0, 1.0, uomPurple', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.font, FontPref.notoSans);
      expect(settings.textScale, 1.0);
      expect(settings.uiScale, 1.0);
      expect(settings.seedColor, SeedColorPref.uomPurple);
    });

    test('round-trips the four appearance keys with exact spec §8 names', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setFont(FontPref.system);
      await settings.setTextScale(1.234);
      await settings.setUiScale(0.82);
      await settings.setSeedColor(SeedColorPref.teal);

      final reloaded = AppSettings(prefs);
      expect(reloaded.font, FontPref.system);
      expect(reloaded.textScale, 1.25);
      expect(reloaded.uiScale, 0.8);
      expect(reloaded.seedColor, SeedColorPref.teal);

      expect(prefs.getString('appearance.font'), 'system');
      expect(prefs.getDouble('appearance.textScale'), 1.25);
      expect(prefs.getDouble('appearance.uiScale'), 0.8);
      expect(prefs.getString('appearance.seedColor'), 'teal');
    });

    test('invalid stored values fall back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        'appearance.font': 'comicSans',
        'appearance.textScale': 'not-a-number',
        'appearance.uiScale': 'huge',
        'appearance.seedColor': 'ultraviolet',
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.font, FontPref.notoSans);
      expect(settings.textScale, 1.0);
      expect(settings.uiScale, 1.0);
      expect(settings.seedColor, SeedColorPref.uomPurple);
    });

    test('non-finite stored scale values fall back to 1.0', () async {
      SharedPreferences.setMockInitialValues({
        'appearance.textScale': double.nan,
        'appearance.uiScale': double.infinity,
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.textScale, 1.0);
      expect(settings.uiScale, 1.0);
    });

    test('out-of-range stored scale values are clamped on read', () async {
      SharedPreferences.setMockInitialValues({
        'appearance.textScale': 0.2,
        'appearance.uiScale': 2.5,
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.textScale, 0.5);
      expect(settings.uiScale, 1.5);
    });
  });

  group('Seed colors and theme resolution', () {
    test('seedColorOf maps uomPurple to #660099 and dynamic to null', () {
      expect(seedColorOf(SeedColorPref.uomPurple), const Color(0xFF660099));
      expect(seedColorOf(SeedColorPref.dynamic), isNull);

      final presetColors = SeedColorPref.values
          .where((p) => p != SeedColorPref.dynamic)
          .map(seedColorOf)
          .toList();
      expect(presetColors, everyElement(isNotNull));
      expect(presetColors.toSet().length, presetColors.length);
    });

    test('fontFamilyFor returns NotoSans or null', () {
      expect(fontFamilyFor(FontPref.notoSans), 'NotoSans');
      expect(fontFamilyFor(FontPref.system), isNull);
    });

    test('dynamic preference uses provided ColorScheme when available', () {
      final dynamicLight = ColorScheme.fromSeed(
        seedColor: const Color(0xFF00AA55),
        brightness: Brightness.light,
      );
      final resolved = colorSchemeFor(
        brightness: Brightness.light,
        seedColor: SeedColorPref.dynamic,
        dynamicColorScheme: dynamicLight,
      );
      expect(resolved.primary, dynamicLight.primary);
      expect(resolved.secondary, dynamicLight.secondary);
      expect(resolved.tertiary, dynamicLight.tertiary);
      expect(resolved.surface, const Color(0xFFFFFFFF));
    });

    test('dynamic preference falls back to uomPurple when unavailable', () {
      final expectedFallback = ColorScheme.fromSeed(
        seedColor: const Color(0xFF660099),
        brightness: Brightness.dark,
      );
      final resolved = colorSchemeFor(
        brightness: Brightness.dark,
        seedColor: SeedColorPref.dynamic,
        dynamicColorScheme: null,
      );
      expect(resolved.primary, expectedFallback.primary);
      expect(resolved.surface, const Color(0xFF121212));
    });
  });

  group('Scaling math', () {
    test('ScaledTextScaler multiplies base scaler output', () {
      const base = TextScaler.linear(1.2);
      const scaled = ScaledTextScaler(base, 1.25);

      expect(scaled.scale(16.0), closeTo(24.0, 1e-9));
      expect(scaled, const ScaledTextScaler(TextScaler.linear(1.2), 1.25));
      expect(
        scaled.hashCode,
        const ScaledTextScaler(TextScaler.linear(1.2), 1.25).hashCode,
      );
    });

    test('scaledMediaQueryData is a no-op at 1.0 / 1.0', () {
      const base = MediaQueryData(
        size: Size(1200, 800),
        devicePixelRatio: 2.0,
        padding: EdgeInsets.fromLTRB(0, 48, 0, 34),
        viewInsets: EdgeInsets.only(bottom: 300),
        viewPadding: EdgeInsets.fromLTRB(0, 48, 0, 34),
        textScaler: TextScaler.linear(1.1),
      );

      final result = scaledMediaQueryData(base, textScale: 1.0, uiScale: 1.0);
      expect(result, base);
    });

    test('scaledMediaQueryData divides size and insets by uiScale', () {
      const base = MediaQueryData(
        size: Size(1200, 900),
        devicePixelRatio: 2.0,
        padding: EdgeInsets.fromLTRB(12, 48, 12, 36),
        viewInsets: EdgeInsets.only(bottom: 300),
        viewPadding: EdgeInsets.fromLTRB(12, 48, 12, 36),
        systemGestureInsets: EdgeInsets.fromLTRB(24, 0, 24, 0),
        textScaler: TextScaler.linear(1.0),
      );

      final up = scaledMediaQueryData(base, textScale: 1.2, uiScale: 1.5);
      expect(up.size, const Size(800, 600));
      expect(up.devicePixelRatio, 3.0);
      expect(up.padding, const EdgeInsets.fromLTRB(8, 32, 8, 24));
      expect(up.viewInsets, const EdgeInsets.only(bottom: 200));
      expect(up.viewPadding, const EdgeInsets.fromLTRB(8, 32, 8, 24));
      expect(up.systemGestureInsets, const EdgeInsets.fromLTRB(16, 0, 16, 0));
      expect(up.textScaler.scale(10), closeTo(12.0, 1e-9));

      final down = scaledMediaQueryData(base, textScale: 1.0, uiScale: 0.75);
      expect(down.size, const Size(1600, 1200));
      expect(down.devicePixelRatio, 1.5);
      expect(down.padding, const EdgeInsets.fromLTRB(16, 64, 16, 48));
      expect(down.viewInsets, const EdgeInsets.only(bottom: 400));
      expect(down.viewPadding, const EdgeInsets.fromLTRB(16, 64, 16, 48));
      expect(down.textScaler, base.textScaler);
    });
  });
}
