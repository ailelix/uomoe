import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/shared/state_views.dart';

import 'feature_toggle.dart';
import 'optional_features.dart';

/// Onboarding step listing optional features from [optionalFeatures]
/// (spec §6.1, outline §2.2).
///
/// Skipped by onboarding and router redirection while [optionalFeatures] is
/// empty (v1).
class FeaturesPage extends ConsumerStatefulWidget {
  const FeaturesPage({super.key, this.features = optionalFeatures});

  final List<OptionalFeature> features;

  @override
  ConsumerState<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends ConsumerState<FeaturesPage> {
  bool _saving = false;
  String? _togglingFeature;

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

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setOnboardingCompleted(true);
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
    final enabledIds = ref.watch(appSettingsProvider).enabledFeatures;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.routeFeatures),
      ),
      body: Column(
        children: [
          Expanded(
            child: widget.features.isEmpty
                ? EmptyState(
                    icon: Icons.extension_outlined,
                    message: l10n.featuresEmpty,
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  12,
                                ),
                                child: Text(
                                  l10n.featuresDescription,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              for (final feature in widget.features)
                                SwitchListTile(
                                  title: Text(feature.title(l10n)),
                                  subtitle: Text(feature.description(l10n)),
                                  secondary: _togglingFeature == feature.id
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : null,
                                  value: enabledIds.contains(feature.id),
                                  onChanged: _togglingFeature == null
                                      ? (value) =>
                                            _toggleFeature(feature.id, value)
                                      : null,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _finish,
                      child: Text(l10n.onboardingFinish),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
