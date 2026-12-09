import 'app_semver.dart';

/// Whether an update check was triggered automatically on launch or by the user.
enum UpdateCheckTrigger { auto, manual }

/// Formats [now] in local time as `yyyy-MM-dd`.
String localDateKey(DateTime now) {
  final local = now.toLocal();
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Decides whether the update dialog should be shown for [latest].
bool shouldPromptUpdate({
  required UpdateCheckTrigger trigger,
  required bool autoCheckEnabled,
  required AppSemver current,
  required AppSemver? latest,
  required String? skippedVersion,
  required String? dismissedDate,
  required DateTime now,
}) {
  if (latest == null || latest <= current) return false;
  if (trigger == UpdateCheckTrigger.manual) return true;
  if (!autoCheckEnabled) return false;
  if (skippedVersion == latest.toString()) return false;
  if (dismissedDate == localDateKey(now)) return false;
  return true;
}
