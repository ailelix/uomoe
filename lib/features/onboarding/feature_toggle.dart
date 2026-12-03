import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'optional_features.dart';

/// Enables or disables an optional feature, performing its sign-in/sign-out
/// side effects. Enabling only persists after a successful interactive login.
Future<void> setFeatureEnabled(
  WidgetRef ref,
  String id,
  bool enabled,
) async {
  final notifier = ref.read(appSettingsProvider.notifier);
  final current = ref.read(appSettingsProvider).enabledFeatures;

  if (enabled) {
    if (current.contains(id)) return;
    if (id == kResourceBookerFeatureId) {
      try {
        final outcome = await ref.read(rbAuthProvider).login();
        if (outcome != LoginOutcome.success) return;
      } catch (_) {
        return;
      }
    }
    await notifier.setEnabledFeatures([...current, id]);
    return;
  }

  if (id == kResourceBookerFeatureId) {
    await ref.read(rbAuthProvider).logout();
  }
  await notifier.setEnabledFeatures(
    current.where((item) => item != id).toList(),
  );
}
