import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/app_info.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/onboarding/feature_toggle.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';
import 'package:uomoe/shared/app_logo.dart';

/// Top-level Settings page matching spec §6.8.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _signingOut = false;
  double? _pendingUiScale;
  bool? _remembersPassword;
  bool _rememberBusy = false;
  String? _togglingFeature;

  @override
  void initState() {
    super.initState();
    _loadRemembersPassword();
  }

  Future<void> _loadRemembersPassword() async {
    try {
      final value = await ref.read(rbAuthProvider).remembersPassword;
      if (mounted) setState(() => _remembersPassword = value);
    } catch (_) {
      if (mounted) setState(() => _remembersPassword = false);
    }
  }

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
    if (_togglingFeature != null) return;
    setState(() => _togglingFeature = id);
    try {
      await setFeatureEnabled(ref, id, enabled);
    } finally {
      if (mounted) {
        setState(() => _togglingFeature = null);
      }
    }
  }

  Future<void> _signInResourceBooker() async {
    try {
      await ref.read(rbAuthProvider).login();
    } catch (_) {}
  }

  Future<void> _toggleRememberPassword(bool value) async {
    final auth = ref.read(rbAuthProvider);
    if (!value) {
      setState(() => _rememberBusy = true);
      try {
        await auth.forgetPassword();
        if (mounted) setState(() => _remembersPassword = false);
      } finally {
        if (mounted) setState(() => _rememberBusy = false);
      }
      return;
    }

    final credentials = await _askForCredentials();
    if (credentials == null || !mounted) return;
    setState(() => _rememberBusy = true);
    try {
      final outcome = await auth.loginWithPassword(credentials, remember: true);
      if (mounted) {
        setState(() => _remembersPassword = outcome == LoginOutcome.success);
      }
    } catch (_) {
      if (mounted) setState(() => _remembersPassword = false);
    } finally {
      if (mounted) setState(() => _rememberBusy = false);
    }
  }

  Future<RbCredentials?> _askForCredentials() async {
    final l10n = AppLocalizations.of(context)!;
    final username = TextEditingController();
    final password = TextEditingController();
    var canSubmit = false;
    final result = await showDialog<RbCredentials>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          void update() {
            setDialogState(() {
              canSubmit =
                  username.text.trim().isNotEmpty && password.text.isNotEmpty;
            });
          }

          return AlertDialog(
            title: Text(l10n.settingsRememberPasswordTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.settingsRememberPasswordRisk),
                const SizedBox(height: 16),
                TextField(
                  controller: username,
                  autofillHints: const [AutofillHints.username],
                  decoration: InputDecoration(
                    labelText: l10n.settingsUsername,
                  ),
                  onChanged: (_) => update(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: password,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: l10n.settingsPassword,
                  ),
                  onChanged: (_) => update(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: canSubmit
                    ? () => Navigator.of(dialogContext).pop(
                          RbCredentials(
                            username: username.text.trim(),
                            password: password.text,
                          ),
                        )
                    : null,
                child: Text(l10n.settingsSignIn),
              ),
            ],
          );
        },
      ),
    );
    username.dispose();
    password.dispose();
    return result;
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

  Future<void> _pickFont(FontPref current) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showDialog<FontPref>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.settingsFontTitle),
        children: [
          for (final pref in FontPref.values)
            ListTile(
              leading: Icon(
                pref == current ? Icons.check : Icons.circle_outlined,
                color: pref == current
                    ? Theme.of(dialogContext).colorScheme.primary
                    : Colors.transparent,
              ),
              title: Text(_fontLabel(l10n, pref)),
              selected: pref == current,
              onTap: () => Navigator.of(dialogContext).pop(pref),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await ref.read(appSettingsProvider.notifier).setFont(selected);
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

  String _fontLabel(AppLocalizations l10n, FontPref pref) => switch (pref) {
    FontPref.notoSans => l10n.settingsFontNotoSans,
    FontPref.system => l10n.settingsFontSystem,
  };

  String _seedColorLabel(AppLocalizations l10n, SeedColorPref pref) =>
      switch (pref) {
        SeedColorPref.uomPurple => l10n.settingsSeedColorUomPurple,
        SeedColorPref.blue => l10n.settingsSeedColorBlue,
        SeedColorPref.teal => l10n.settingsSeedColorTeal,
        SeedColorPref.green => l10n.settingsSeedColorGreen,
        SeedColorPref.orange => l10n.settingsSeedColorOrange,
        SeedColorPref.red => l10n.settingsSeedColorRed,
        SeedColorPref.pink => l10n.settingsSeedColorPink,
        SeedColorPref.mono => l10n.settingsSeedColorMono,
        SeedColorPref.dynamic => l10n.settingsSeedColorDynamic,
      };

  String _localeLabel(AppLocalizations l10n, LocalePref pref) => switch (pref) {
    LocalePref.system => l10n.settingsLanguageSystem,
    LocalePref.en => l10n.settingsLanguageEn,
    LocalePref.zh => l10n.settingsLanguageZh,
  };

  String _percentLabel(double scale) => '${(scale * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final dynamicColors = ref.watch(dynamicColorSchemesProvider);
    final sessionAsync = ref.watch(canvasSessionProvider);
    final sessionState =
        sessionAsync.whenOrNull(data: (s) => s) ?? SessionState.signedOut;
    final rbSessionState =
        ref.watch(rbSessionProvider).whenOrNull(data: (s) => s) ??
            SessionState.signedOut;
    final resourceBookerEnabled = settings.enabledFeatures.contains(
      kResourceBookerFeatureId,
    );

    final displayedUiScale = clampUiScale(_pendingUiScale ?? settings.uiScale);
    final availableSeedColors = [
      for (final pref in SeedColorPref.values)
        if (pref != SeedColorPref.dynamic || dynamicColors != null) pref,
    ];
    final effectiveSeedColor =
        settings.seedColor == SeedColorPref.dynamic && dynamicColors == null
        ? SeedColorPref.uomPurple
        : settings.seedColor;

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
                  if (resourceBookerEnabled) ...[
                    ListTile(
                      leading: const Icon(Icons.meeting_room_outlined),
                      title: Text(l10n.settingsAccountResourceBooker),
                      subtitle: Text(_sessionLabel(l10n, rbSessionState)),
                      trailing: rbSessionState == SessionState.signedIn
                          ? null
                          : TextButton(
                              onPressed: _signInResourceBooker,
                              child: Text(l10n.needsLoginBannerAction),
                            ),
                    ),
                    SwitchListTile(
                      secondary: _rememberBusy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.password_outlined),
                      title: Text(l10n.settingsRememberPassword),
                      subtitle: Text(l10n.settingsRememberPasswordHint),
                      value: _remembersPassword ?? false,
                      onChanged: _rememberBusy || _remembersPassword == null
                          ? null
                          : _toggleRememberPassword,
                    ),
                  ],
                  if (optionalFeatures.isNotEmpty) ...[
                    const Divider(),
                    _SectionHeader(l10n.settingsSectionFeatures),
                    for (final feature in optionalFeatures)
                      SwitchListTile(
                        secondary: _togglingFeature == feature.id
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        title: Text(feature.title(l10n)),
                        subtitle: Text(feature.description(l10n)),
                        value: settings.enabledFeatures.contains(feature.id),
                        onChanged: _togglingFeature == null
                            ? (value) => _toggleFeature(feature.id, value)
                            : null,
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
                    leading: const Icon(Icons.brightness_6_outlined),
                    title: Text(l10n.settingsThemeTitle),
                    subtitle: Text(_themeLabel(l10n, settings.theme)),
                    onTap: () => _pickTheme(settings.theme),
                  ),
                  ListTile(
                    leading: const Icon(Icons.font_download_outlined),
                    title: Text(l10n.settingsFontTitle),
                    subtitle: Text(_fontLabel(l10n, settings.font)),
                    onTap: () => _pickFont(settings.font),
                  ),
                  _ScaleSliderTile(
                    icon: Icons.format_size,
                    title: l10n.settingsTextSizeTitle,
                    valueLabel: _percentLabel(settings.textScale),
                    value: clampTextScale(settings.textScale),
                    min: minTextScale,
                    max: maxTextScale,
                    divisions: ((maxTextScale - minTextScale) / scaleStep)
                        .round(),
                    onChanged: (value) {
                      final snapped = clampTextScale(value);
                      if (snapped != settings.textScale) {
                        ref
                            .read(appSettingsProvider.notifier)
                            .setTextScale(snapped);
                      }
                    },
                    footer: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        l10n.settingsTextSizeSample,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  _ScaleSliderTile(
                    icon: Icons.aspect_ratio,
                    title: l10n.settingsUiScaleTitle,
                    subtitle: l10n.settingsUiScaleSubtitle,
                    valueLabel: _percentLabel(displayedUiScale),
                    value: displayedUiScale,
                    min: minUiScale,
                    max: maxUiScale,
                    divisions: ((maxUiScale - minUiScale) / scaleStep).round(),
                    onChanged: (value) {
                      setState(() => _pendingUiScale = clampUiScale(value));
                    },
                    onChangeEnd: (value) {
                      final snapped = clampUiScale(value);
                      setState(() => _pendingUiScale = null);
                      if (snapped != settings.uiScale) {
                        ref
                            .read(appSettingsProvider.notifier)
                            .setUiScale(snapped);
                      }
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.palette_outlined),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.settingsSeedColorTitle,
                                    style: theme.textTheme.bodyLarge,
                                  ),
                                  Text(
                                    _seedColorLabel(l10n, effectiveSeedColor),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.only(left: 40),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final pref in availableSeedColors)
                                _ColorSwatchButton(
                                  color: pref == SeedColorPref.dynamic
                                      ? (theme.brightness == Brightness.dark
                                            ? dynamicColors!.dark.primary
                                            : dynamicColors!.light.primary)
                                      : seedColorOf(pref)!,
                                  label: _seedColorLabel(l10n, pref),
                                  selected: pref == effectiveSeedColor,
                                  isDynamic: pref == SeedColorPref.dynamic,
                                  isMono: pref == SeedColorPref.mono,
                                  onTap: () {
                                    if (pref != settings.seedColor) {
                                      ref
                                          .read(appSettingsProvider.notifier)
                                          .setSeedColor(pref);
                                    }
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                      applicationIcon: const Padding(
                        padding: EdgeInsets.all(8),
                        child: AppLogo(size: 64),
                      ),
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

class _ScaleSliderTile extends StatelessWidget {
  const _ScaleSliderTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onChangeEnd,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.bodyLarge),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                valueLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              label: valueLabel,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(40, 4, 0, 4),
              child: footer,
            ),
        ],
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.label,
    required this.selected,
    required this.isDynamic,
    this.isMono = false,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final bool isDynamic;

  /// Draws a half-black, half-white swatch instead of [color].
  final bool isMono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = isMono
        ? Colors.grey
        : (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
              ? Colors.white
              : Colors.black);

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isMono ? null : color,
              gradient: isMono
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.black,
                        Colors.black,
                        Colors.white,
                        Colors.white,
                      ],
                      stops: [0, 0.5, 0.5, 1],
                    )
                  : null,
              border: Border.all(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.outlineVariant,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: selected
                ? Icon(Icons.check, size: 20, color: iconColor)
                : (isDynamic
                      ? Icon(Icons.wallpaper, size: 18, color: iconColor)
                      : null),
          ),
        ),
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
