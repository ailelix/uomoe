import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/startup_redirect.dart';

import 'disclaimer_text.dart';

/// Displays the full disclaimer text (spec §6.1, §10).
///
/// During onboarding (`readOnly: false`), requires ticking the agreement
/// checkbox before enabling Continue. From Settings (`readOnly: true`), shows
/// the same text in read-only mode.
class DisclaimerPage extends ConsumerStatefulWidget {
  const DisclaimerPage({super.key, this.readOnly = false});

  final bool readOnly;

  @override
  ConsumerState<DisclaimerPage> createState() => _DisclaimerPageState();
}

class _DisclaimerPageState extends ConsumerState<DisclaimerPage> {
  bool _agreed = false;
  bool _saving = false;

  Future<void> _onContinue() async {
    if (!_agreed || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setAcceptedDisclaimerVersion(currentDisclaimerVersion);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context);
    final paragraphs = disclaimerText(locale).split('\n\n');

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.readOnly,
        title: Text(l10n.routeDisclaimer),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < paragraphs.length; i++) ...[
                        if (i > 0) const SizedBox(height: 16),
                        Text(
                          paragraphs[i],
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.6,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!widget.readOnly) ...[
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CheckboxListTile(
                          value: _agreed,
                          onChanged: _saving
                              ? null
                              : (value) =>
                                    setState(() => _agreed = value ?? false),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.disclaimerAgreeCheckbox),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: _agreed && !_saving ? _onContinue : null,
                          child: Text(l10n.onboardingContinue),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
