import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/settings/settings_providers.dart';
import '../../core/update/app_semver.dart';
import '../../core/update/github_release_client.dart';
import '../../core/update/release_info.dart';
import '../../core/update/update_policy.dart';
import 'update_dialog.dart';
import 'update_providers.dart';

/// Result of checking GitHub Releases for an update.
sealed class UpdateCheckOutcome {
  const UpdateCheckOutcome();
}

final class UpdateAvailable extends UpdateCheckOutcome {
  const UpdateAvailable(this.release);

  final ReleaseInfo release;
}

final class UpToDate extends UpdateCheckOutcome {
  const UpToDate();
}

final class UpdateSuppressed extends UpdateCheckOutcome {
  const UpdateSuppressed();
}

final class UpdateCheckFailed extends UpdateCheckOutcome {
  const UpdateCheckFailed(this.error);

  final Object error;
}

/// Checks GitHub Releases against [current] and [settings].
///
/// Auto checks with [AppSettingsState.updateAutoCheck] disabled return
/// [UpdateSuppressed] immediately without making a network request.
Future<UpdateCheckOutcome> checkForUpdate({
  required GithubReleaseClient client,
  required AppSemver current,
  required AppSettingsState settings,
  required UpdateCheckTrigger trigger,
  DateTime? now,
}) async {
  if (trigger == UpdateCheckTrigger.auto && !settings.updateAutoCheck) {
    return const UpdateSuppressed();
  }

  final ReleaseInfo release;
  try {
    release = await client.fetchLatest();
  } catch (error) {
    return UpdateCheckFailed(error);
  }

  final latest = release.version;
  if (latest == null || latest <= current) {
    return const UpToDate();
  }

  final prompt = shouldPromptUpdate(
    trigger: trigger,
    autoCheckEnabled: settings.updateAutoCheck,
    current: current,
    latest: latest,
    skippedVersion: settings.updateSkippedVersion,
    dismissedDate: settings.updateDismissedDate,
    now: now ?? DateTime.now(),
  );
  if (!prompt) {
    return const UpdateSuppressed();
  }

  return UpdateAvailable(release);
}

bool _launchUpdateChecked = false;

/// Resets the per-process launch update-check guard for tests.
@visibleForTesting
void resetLaunchUpdateCheckForTesting() {
  _launchUpdateChecked = false;
}

/// Runs the automatic update check once per process after the main shell mounts.
///
/// Failures are swallowed silently so startup is never disrupted.
Future<void> runLaunchUpdateCheck(BuildContext context, WidgetRef ref) async {
  if (_launchUpdateChecked) return;
  _launchUpdateChecked = true;

  final client = ref.read(githubReleaseClientProvider);
  final settings = ref.read(appSettingsProvider);
  final outcome = await checkForUpdate(
    client: client,
    current: currentAppSemver,
    settings: settings,
    trigger: UpdateCheckTrigger.auto,
  );
  if (!context.mounted) return;
  if (outcome is UpdateAvailable) {
    await showUpdateDialog(context, ref, outcome.release);
  }
}
