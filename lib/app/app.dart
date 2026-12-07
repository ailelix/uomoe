import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/router.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/theme.dart';

/// Maps [LocalePref] to a concrete [Locale] override, or `null` to follow the
/// system locale.
Locale? localeFor(LocalePref pref) => switch (pref) {
  LocalePref.system => null,
  LocalePref.en => const Locale('en'),
  LocalePref.zh => const Locale('zh'),
};

/// Composes a platform [TextScaler] with a user-selected multiplier [factor],
/// preserving nonlinear platform scaling (such as Android 14+ font scaling).
@immutable
class ScaledTextScaler extends TextScaler {
  const ScaledTextScaler(this.base, this.factor) : assert(factor > 0);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  @Deprecated('Use scale instead.')
  double get textScaleFactor => base.scale(1.0) * factor;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScaledTextScaler &&
          base == other.base &&
          factor == other.factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// Computes the [MediaQueryData] seen by the scaled app subtree.
///
/// - When both [textScale] and [uiScale] are `1.0`, returns [data] unchanged.
/// - When [textScale] != `1.0`, wraps `data.textScaler` in [ScaledTextScaler].
/// - When [uiScale] != `1.0`, divides `size`, `padding`, `viewInsets`,
///   `viewPadding`, and `systemGestureInsets` by `uiScale`, and multiplies
///   `devicePixelRatio` by `uiScale`.
MediaQueryData scaledMediaQueryData(
  MediaQueryData data, {
  required double textScale,
  required double uiScale,
}) {
  final effectiveTextScale = clampTextScale(textScale);
  final effectiveUiScale = clampUiScale(uiScale);

  if (effectiveTextScale == 1.0 && effectiveUiScale == 1.0) {
    return data;
  }

  final textScaler = effectiveTextScale == 1.0
      ? data.textScaler
      : ScaledTextScaler(data.textScaler, effectiveTextScale);

  if (effectiveUiScale == 1.0) {
    return data.copyWith(textScaler: textScaler);
  }

  return data.copyWith(
    size: data.size / effectiveUiScale,
    devicePixelRatio: data.devicePixelRatio * effectiveUiScale,
    padding: data.padding / effectiveUiScale,
    viewInsets: data.viewInsets / effectiveUiScale,
    viewPadding: data.viewPadding / effectiveUiScale,
    systemGestureInsets: data.systemGestureInsets / effectiveUiScale,
    textScaler: textScaler,
  );
}

/// Wraps [child] for `MaterialApp.builder` using [textScale] and [uiScale].
///
/// At `uiScale == 1.0`, no scaling layout or transform wrapper is inserted
/// (returning [child] unchanged when `textScale == 1.0`, or only wrapping in
/// [MediaQuery] when `textScale != 1.0`).
Widget buildScaledApp(
  BuildContext context, {
  required Widget child,
  required double textScale,
  required double uiScale,
}) {
  final effectiveTextScale = clampTextScale(textScale);
  final effectiveUiScale = clampUiScale(uiScale);

  if (effectiveUiScale == 1.0 && effectiveTextScale == 1.0) {
    return child;
  }

  final mediaQuery = MediaQuery.of(context);
  final scaledData = scaledMediaQueryData(
    mediaQuery,
    textScale: effectiveTextScale,
    uiScale: effectiveUiScale,
  );

  if (effectiveUiScale == 1.0) {
    return MediaQuery(data: scaledData, child: child);
  }

  final scaledSize = scaledData.size;
  return OverflowBox(
    alignment: Alignment.topLeft,
    minWidth: scaledSize.width,
    maxWidth: scaledSize.width,
    minHeight: scaledSize.height,
    maxHeight: scaledSize.height,
    child: Transform.scale(
      scale: effectiveUiScale,
      alignment: Alignment.topLeft,
      child: MediaQuery(data: scaledData, child: child),
    ),
  );
}

/// Root application widget configuring routing, Material 3 theme, and l10n.
class UomoeApp extends ConsumerStatefulWidget {
  const UomoeApp({super.key});

  @override
  ConsumerState<UomoeApp> createState() => _UomoeAppState();
}

class _UomoeAppState extends ConsumerState<UomoeApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAccessibilityFeatures() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final dynamicColors = ref.watch(dynamicColorSchemesProvider);
    final router = ref.watch(routerProvider);
    final systemDisableAnimations =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    final effectiveReduceMotion =
        settings.reduceMotion || systemDisableAnimations;

    return MaterialApp.router(
      routerConfig: router,
      onGenerateTitle: (context) =>
          AppLocalizations.of(context)?.appTitle ?? 'uomoe',
      theme: buildLightTheme(
        font: settings.font,
        seedColor: settings.seedColor,
        dynamicColorScheme: dynamicColors?.light,
        reduceMotion: effectiveReduceMotion,
      ),
      darkTheme: buildDarkTheme(
        font: settings.font,
        seedColor: settings.seedColor,
        dynamicColorScheme: dynamicColors?.dark,
        reduceMotion: effectiveReduceMotion,
      ),
      themeMode: themeModeFor(settings.theme),
      locale: localeFor(settings.locale),
      supportedLocales: AppLocalizations.supportedLocales,
      // Not AppLocalizations.localizationsDelegates: gen-l10n wires in
      // flutter_localizations' Material delegate, whose MaterialLocalizations
      // type differs from material_ui's, so non-English locales would crash.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        if (locale != null) {
          for (final supported in supportedLocales) {
            if (supported.languageCode == locale.languageCode) {
              return supported;
            }
          }
        }
        return const Locale('en');
      },
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return buildScaledApp(
          context,
          child: child,
          textScale: settings.textScale,
          uiScale: settings.uiScale,
        );
      },
    );
  }
}
