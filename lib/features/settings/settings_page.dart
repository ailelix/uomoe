import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/app_info.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';

/// Top-level Settings page matching spec §6.8.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _signingOut = false;

  Future<void> _confirmAndSignOut() async {
    if (_signingOut) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsSignOutConfirmTitle),
        content: Text(l10n.settingsSignOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsSignOut),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final canvasAuth = ref.read(canvasAuthProvider);
    setState(() => _signingOut = true);
    try {
      await canvasAuth.logout();
    } finally {
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

  Future<void> _toggleFeature(String id, bool enabled) async {
    final current = ref.read(appSettingsProvider).enabledFeatures;
    final next = enabled
        ? (current.contains(id) ? current : [...current, id])
        : current.where((item) => item != id).toList();
    await ref.read(appSettingsProvider.notifier).setEnabledFeatures(next);
  }

  Future<void> _pickTheme(ThemePref current) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showDialog<ThemePref>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.settingsThemeTitle),
        children: [
          for (final pref in ThemePref.values)
            ListTile(
              leading: Icon(
                pref == current ? Icons.check : Icons.circle_outlined,
                color: pref == current
                    ? Theme.of(dialogContext).colorScheme.primary
                    : Colors.transparent,
              ),
              title: Text(_themeLabel(l10n, pref)),
              selected: pref == current,
              onTap: () => Navigator.of(dialogContext).pop(pref),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await ref.read(appSettingsProvider.notifier).setTheme(selected);
    }
  }

  Future<void> _pickLanguage(LocalePref current) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showDialog<LocalePref>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.settingsLanguageTitle),
        children: [
          for (final pref in LocalePref.values)
            ListTile(
              leading: Icon(
                pref == current ? Icons.check : Icons.circle_outlined,
                color: pref == current
                    ? Theme.of(dialogContext).colorScheme.primary
                    : Colors.transparent,
              ),
              title: Text(_localeLabel(l10n, pref)),
              selected: pref == current,
              onTap: () => Navigator.of(dialogContext).pop(pref),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await ref.read(appSettingsProvider.notifier).setLocale(selected);
    }
  }

  String _sessionLabel(AppLocalizations l10n, SessionState state) =>
      switch (state) {
        SessionState.signedIn => l10n.settingsAccountSignedIn,
        SessionState.needsInteractiveLogin =>
          l10n.settingsAccountSessionExpired,
        SessionState.signedOut => l10n.settingsAccountSignedOut,
      };

  String _themeLabel(AppLocalizations l10n, ThemePref pref) => switch (pref) {
    ThemePref.system => l10n.settingsThemeSystem,
    ThemePref.light => l10n.settingsThemeLight,
    ThemePref.dark => l10n.settingsThemeDark,
  };

  String _localeLabel(AppLocalizations l10n, LocalePref pref) => switch (pref) {
    LocalePref.system => l10n.settingsLanguageSystem,
    LocalePref.en => l10n.settingsLanguageEn,
    LocalePref.zh => l10n.settingsLanguageZh,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(appSettingsProvider);
    final sessionAsync = ref.watch(canvasSessionProvider);
    final sessionState =
        sessionAsync.whenOrNull(data: (s) => s) ?? SessionState.signedOut;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionHeader(l10n.settingsSectionAccount),
                  ListTile(
                    leading: const Icon(Icons.account_circle_outlined),
                    title: Text(l10n.settingsAccountCanvas),
                    subtitle: Text(_sessionLabel(l10n, sessionState)),
                    trailing: _signingOut
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : TextButton(
                            onPressed: sessionState == SessionState.signedOut
                                ? null
                                : _confirmAndSignOut,
                            child: Text(l10n.settingsSignOut),
                          ),
                  ),
                  if (optionalFeatures.isNotEmpty) ...[
                    const Divider(),
                    _SectionHeader(l10n.settingsSectionFeatures),
                    for (final feature in optionalFeatures)
                      SwitchListTile(
                        title: Text(feature.title(l10n)),
                        subtitle: Text(feature.description(l10n)),
                        value: settings.enabledFeatures.contains(feature.id),
                        onChanged: (value) => _toggleFeature(feature.id, value),
                      ),
                  ],
                  const Divider(),
                  _SectionHeader(l10n.settingsSectionCourses),
                  ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: Text(l10n.routeManageCourses),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/settings/courses'),
                  ),
                  const Divider(),
                  _SectionHeader(l10n.settingsSectionMessages),
                  SwitchListTile(
                    secondary: const Icon(Icons.view_stream_outlined),
                    title: Text(l10n.settingsMessagesTimelineTitle),
                    subtitle: Text(l10n.settingsMessagesTimelineSubtitle),
                    value: settings.messagesTimeline,
                    onChanged: (value) => ref
                        .read(appSettingsProvider.notifier)
                        .setMessagesTimeline(value),
                  ),
                  const Divider(),
                  _SectionHeader(l10n.settingsSectionAppearance),
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: Text(l10n.settingsThemeTitle),
                    subtitle: Text(_themeLabel(l10n, settings.theme)),
                    onTap: () => _pickTheme(settings.theme),
                  ),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(l10n.settingsLanguageTitle),
                    subtitle: Text(_localeLabel(l10n, settings.locale)),
                    onTap: () => _pickLanguage(settings.locale),
                  ),
                  const Divider(),
                  _SectionHeader(l10n.settingsSectionStorage),
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(l10n.routeDownloads),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/settings/downloads'),
                  ),
                  const Divider(),
                  _SectionHeader(l10n.settingsSectionAbout),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(l10n.routeDisclaimer),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/settings/disclaimer'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.gavel_outlined),
                    title: Text(l10n.settingsLicenses),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: l10n.appTitle,
                      applicationVersion: appVersion,
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(l10n.settingsVersion),
                    subtitle: const Text(appVersion),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/settings/about'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
