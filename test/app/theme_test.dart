import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/theme.dart';

const Map<String, Color> _lightSurfaces = {
  'surface': Color(0xFFFFFFFF),
  'surfaceBright': Color(0xFFFFFFFF),
  'surfaceDim': Color(0xFFE0E0E0),
  'surfaceContainerLowest': Color(0xFFFFFFFF),
  'surfaceContainerLow': Color(0xFFF7F7F7),
  'surfaceContainer': Color(0xFFF2F2F2),
  'surfaceContainerHigh': Color(0xFFECECEC),
  'surfaceContainerHighest': Color(0xFFE6E6E6),
  'onSurface': Color(0xFF1C1C1C),
  'onSurfaceVariant': Color(0xFF474747),
  'outline': Color(0xFF777777),
  'outlineVariant': Color(0xFFC7C7C7),
  'inverseSurface': Color(0xFF303030),
  'onInverseSurface': Color(0xFFF2F2F2),
};

const Map<String, Color> _darkSurfaces = {
  'surface': Color(0xFF121212),
  'surfaceBright': Color(0xFF383838),
  'surfaceDim': Color(0xFF121212),
  'surfaceContainerLowest': Color(0xFF0D0D0D),
  'surfaceContainerLow': Color(0xFF1A1A1A),
  'surfaceContainer': Color(0xFF1E1E1E),
  'surfaceContainerHigh': Color(0xFF282828),
  'surfaceContainerHighest': Color(0xFF333333),
  'onSurface': Color(0xFFE6E6E6),
  'onSurfaceVariant': Color(0xFFC4C4C4),
  'outline': Color(0xFF8E8E8E),
  'outlineVariant': Color(0xFF444444),
  'inverseSurface': Color(0xFFE6E6E6),
  'onInverseSurface': Color(0xFF303030),
};

Map<String, Color> _surfacesOf(ColorScheme scheme) => {
  'surface': scheme.surface,
  'surfaceBright': scheme.surfaceBright,
  'surfaceDim': scheme.surfaceDim,
  'surfaceContainerLowest': scheme.surfaceContainerLowest,
  'surfaceContainerLow': scheme.surfaceContainerLow,
  'surfaceContainer': scheme.surfaceContainer,
  'surfaceContainerHigh': scheme.surfaceContainerHigh,
  'surfaceContainerHighest': scheme.surfaceContainerHighest,
  'onSurface': scheme.onSurface,
  'onSurfaceVariant': scheme.onSurfaceVariant,
  'outline': scheme.outline,
  'outlineVariant': scheme.outlineVariant,
  'inverseSurface': scheme.inverseSurface,
  'onInverseSurface': scheme.onInverseSurface,
};

void main() {
  group('colorSchemeFor', () {
    for (final seed in [SeedColorPref.uomPurple, SeedColorPref.blue]) {
      for (final brightness in Brightness.values) {
        final label = '$seed ${brightness.name}';

        test('$label uses neutral surfaces', () {
          final scheme = colorSchemeFor(
            brightness: brightness,
            seedColor: seed,
          );

          expect(
            _surfacesOf(scheme),
            brightness == Brightness.light ? _lightSurfaces : _darkSurfaces,
          );
          expect(scheme.surfaceTint, Colors.transparent);
        });

        test('$label keeps seeded accent colours', () {
          final scheme = colorSchemeFor(
            brightness: brightness,
            seedColor: seed,
          );
          final seeded = ColorScheme.fromSeed(
            seedColor: seedColorOf(seed)!,
            brightness: brightness,
          );

          expect(scheme.primary, seeded.primary);
          expect(scheme.onPrimary, seeded.onPrimary);
          expect(scheme.secondary, seeded.secondary);
          expect(scheme.tertiary, seeded.tertiary);
          expect(scheme.error, seeded.error);
        });
      }
    }

    test('dynamic schemes are neutralized too', () {
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E7D32),
        brightness: Brightness.dark,
      );
      final scheme = colorSchemeFor(
        brightness: Brightness.dark,
        seedColor: SeedColorPref.dynamic,
        dynamicColorScheme: dynamicScheme,
      );

      expect(_surfacesOf(scheme), _darkSurfaces);
      expect(scheme.primary, dynamicScheme.primary);
    });
  });

  group('textThemeForPlatform', () {
    final base = Typography.material2021().englishLike;

    test(
      'desktop bumps body and label text by one pixel, bodySmall by two',
      () {
        for (final platform in [
          TargetPlatform.linux,
          TargetPlatform.macOS,
          TargetPlatform.windows,
        ]) {
          final bumped = textThemeForPlatform(base, platform: platform);

          expect(bumped.bodyLarge!.fontSize, base.bodyLarge!.fontSize! + 1);
          expect(bumped.bodyMedium!.fontSize, base.bodyMedium!.fontSize! + 1);
          expect(bumped.bodySmall!.fontSize, base.bodySmall!.fontSize! + 2);
          expect(bumped.labelLarge!.fontSize, base.labelLarge!.fontSize! + 1);
          expect(bumped.labelMedium!.fontSize, base.labelMedium!.fontSize! + 1);
          expect(bumped.titleLarge!.fontSize, base.titleLarge!.fontSize);
          expect(bumped.headlineSmall!.fontSize, base.headlineSmall!.fontSize);
        }
      },
    );

    test('mobile and web keep the base sizes', () {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.fuchsia,
      ]) {
        final theme = textThemeForPlatform(base, platform: platform);
        expect(theme.bodyMedium!.fontSize, base.bodyMedium!.fontSize);
      }

      final web = textThemeForPlatform(
        base,
        platform: TargetPlatform.linux,
        isWeb: true,
      );
      expect(web.bodyMedium!.fontSize, base.bodyMedium!.fontSize);
    });

    test(
      'buildLightTheme and buildDarkTheme apply the platform explicitly',
      () {
        for (final desktop in [
          buildLightTheme(platform: TargetPlatform.linux),
          buildDarkTheme(platform: TargetPlatform.macOS),
        ]) {
          final localized = ThemeData.localize(
            desktop,
            desktop.typography.englishLike,
          );
          expect(
            localized.textTheme.bodyMedium!.fontSize,
            base.bodyMedium!.fontSize! + 1,
          );
          expect(
            localized.textTheme.titleLarge!.fontSize,
            base.titleLarge!.fontSize,
          );
        }

        final mobile = ThemeData.localize(
          buildLightTheme(platform: TargetPlatform.android),
          Typography.material2021(platform: TargetPlatform.android).englishLike,
        );
        expect(
          mobile.textTheme.bodyMedium!.fontSize,
          base.bodyMedium!.fontSize,
        );
      },
    );
  });

  group('monochrome seed', () {
    bool isGrey(Color c) => c.r == c.g && c.g == c.b;

    test('primary is black in light mode and white in dark mode', () {
      final light = colorSchemeFor(
        brightness: Brightness.light,
        seedColor: SeedColorPref.mono,
      );
      final dark = colorSchemeFor(
        brightness: Brightness.dark,
        seedColor: SeedColorPref.mono,
      );
      expect(light.primary, const Color(0xFF000000));
      expect(dark.primary, const Color(0xFFFFFFFF));
    });

    test('accent roles carry no hue', () {
      for (final brightness in Brightness.values) {
        final scheme = colorSchemeFor(
          brightness: brightness,
          seedColor: SeedColorPref.mono,
        );
        for (final color in [
          scheme.primary,
          scheme.onPrimary,
          scheme.primaryContainer,
          scheme.secondary,
          scheme.secondaryContainer,
          scheme.tertiary,
        ]) {
          expect(isGrey(color), isTrue, reason: '$brightness $color');
        }
      }
    });
  });

  test('ink ripple is disabled in both themes', () {
    expect(buildLightTheme().splashFactory, same(NoSplash.splashFactory));
    expect(buildDarkTheme().splashFactory, same(NoSplash.splashFactory));
  });
}
