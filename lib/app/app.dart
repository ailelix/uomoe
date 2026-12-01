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

/// Root application widget configuring routing, Material 3 theme, and l10n.
class UomoeApp extends ConsumerWidget {
  const UomoeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      routerConfig: router,
      onGenerateTitle: (context) =>
          AppLocalizations.of(context)?.appTitle ?? 'uomoe',
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: themeModeFor(settings.theme),
      locale: localeFor(settings.locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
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
    );
  }
}
