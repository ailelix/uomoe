import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Asks for Resource Booker credentials to remember; null when cancelled.
Future<RbCredentials?> showRbCredentialsDialog(BuildContext context) {
  return showDialog<RbCredentials>(
    context: context,
    builder: (_) => const _RbCredentialsDialog(),
  );
}

/// Owns its text controllers: `showDialog` returns as soon as the dialog is
/// popped, while its fields are still on screen for the exit animation, so
/// the caller must not dispose them. Disposing them there made the closing
/// dialog use dead controllers and broke the widget tree.
class _RbCredentialsDialog extends StatefulWidget {
  const _RbCredentialsDialog();

  @override
  State<_RbCredentialsDialog> createState() => _RbCredentialsDialogState();
}

class _RbCredentialsDialogState extends State<_RbCredentialsDialog> {
  final _username = TextEditingController();
  final _password = TextEditingController();

  bool get _canSubmit =>
      _username.text.trim().isNotEmpty && _password.text.isNotEmpty;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.settingsRememberPasswordTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.settingsRememberPasswordRisk),
          const SizedBox(height: 16),
          TextField(
            controller: _username,
            autofillHints: const [AutofillHints.username],
            decoration: InputDecoration(labelText: l10n.settingsUsername),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: l10n.settingsPassword),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _canSubmit
              ? () => Navigator.of(context).pop(
                  RbCredentials(
                    username: _username.text.trim(),
                    password: _password.text,
                  ),
                )
              : null,
          child: Text(l10n.settingsSignIn),
        ),
      ],
    );
  }
}
