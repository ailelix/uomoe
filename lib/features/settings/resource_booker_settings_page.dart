import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/onboarding/feature_toggle.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';

/// Settings → Resource Booker: turn booking on or off, remember the
/// password, sign out.
class ResourceBookerSettingsPage extends ConsumerStatefulWidget {
  const ResourceBookerSettingsPage({super.key});

  @override
  ConsumerState<ResourceBookerSettingsPage> createState() =>
      _ResourceBookerSettingsPageState();
}

class _ResourceBookerSettingsPageState
    extends ConsumerState<ResourceBookerSettingsPage> {
  bool _toggling = false;
  bool? _remembersPassword;
  bool _rememberBusy = false;
  bool _signingOut = false;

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

  Future<void> _toggleBooking(bool enabled) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      await setFeatureEnabled(ref, kResourceBookerFeatureId, enabled);
    } finally {
      if (mounted) setState(() => _toggling = false);
      // Turning booking off signs out, which also forgets the password.
      await _loadRemembersPassword();
    }
  }

  Future<void> _signIn() async {
    try {
      await ref.read(rbAuthProvider).login();
    } catch (_) {}
  }

  Future<void> _confirmAndSignOut() async {
    if (_signingOut) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsRbSignOutConfirmTitle),
        content: Text(l10n.settingsRbSignOutConfirmBody),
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
    setState(() => _signingOut = true);
    try {
      await ref.read(rbAuthProvider).logout();
    } finally {
      if (mounted) setState(() => _signingOut = false);
      await _loadRemembersPassword();
    }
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
                  decoration: InputDecoration(labelText: l10n.settingsUsername),
                  onChanged: (_) => update(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: password,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(labelText: l10n.settingsPassword),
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

  String _sessionLabel(AppLocalizations l10n, SessionState state) =>
      switch (state) {
        SessionState.signedIn => l10n.settingsAccountSignedIn,
        SessionState.needsInteractiveLogin =>
          l10n.settingsAccountSessionExpired,
        SessionState.signedOut => l10n.settingsAccountSignedOut,
      };

  Widget _busy() => const SizedBox(
    width: 20,
    height: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final enabled = ref
        .watch(appSettingsProvider)
        .enabledFeatures
        .contains(kResourceBookerFeatureId);
    final session =
        ref.watch(rbSessionProvider).whenOrNull(data: (s) => s) ??
        SessionState.signedOut;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAccountResourceBooker)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    secondary: _toggling
                        ? _busy()
                        : const Icon(Icons.meeting_room_outlined),
                    title: Text(l10n.settingsRbEnable),
                    subtitle: Text(l10n.optionalResourceBookerDescription),
                    value: enabled,
                    onChanged: _toggling ? null : _toggleBooking,
                  ),
                  if (enabled) ...[
                    const Divider(),
                    _SectionHeader(l10n.settingsSectionAccount),
                    ListTile(
                      leading: const Icon(Icons.account_circle_outlined),
                      title: Text(l10n.settingsAccountResourceBooker),
                      subtitle: Text(_sessionLabel(l10n, session)),
                      trailing: session == SessionState.signedIn
                          ? null
                          : TextButton(
                              onPressed: _signIn,
                              child: Text(l10n.settingsSignIn),
                            ),
                    ),
                    SwitchListTile(
                      secondary: _rememberBusy
                          ? _busy()
                          : const Icon(Icons.password_outlined),
                      title: Text(l10n.settingsRememberPassword),
                      subtitle: Text(l10n.settingsRememberPasswordHint),
                      value: _remembersPassword ?? false,
                      onChanged: _rememberBusy || _remembersPassword == null
                          ? null
                          : _toggleRememberPassword,
                    ),
                    ListTile(
                      leading: _signingOut
                          ? _busy()
                          : Icon(Icons.logout, color: theme.colorScheme.error),
                      title: Text(
                        l10n.settingsSignOut,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      subtitle: Text(l10n.settingsRbSignOutHint),
                      enabled:
                          session != SessionState.signedOut && !_signingOut,
                      onTap: _confirmAndSignOut,
                    ),
                  ],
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
