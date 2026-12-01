import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_status.dart';

/// Compact Material 3 status badge for an [AssignmentStatus] (spec §6.5, §6.5.2).
class AssignmentStatusChip extends StatelessWidget {
  const AssignmentStatusChip({
    super.key,
    required this.status,
  });

  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final (String label, Color bg, Color fg) = switch (status) {
      AssignmentStatus.notSubmitted => (
        l10n.assignmentStatusNotSubmitted,
        colorScheme.surfaceContainerHighest,
        colorScheme.onSurfaceVariant,
      ),
      AssignmentStatus.submitted => (
        l10n.assignmentStatusSubmitted,
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
      AssignmentStatus.late => (
        l10n.assignmentStatusLate,
        colorScheme.tertiaryContainer,
        colorScheme.onTertiaryContainer,
      ),
      AssignmentStatus.missing => (
        l10n.assignmentStatusMissing,
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      AssignmentStatus.graded => (
        l10n.assignmentStatusGraded,
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
      AssignmentStatus.excused => (
        l10n.assignmentStatusExcused,
        colorScheme.surfaceContainerHigh,
        colorScheme.onSurfaceVariant,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Formats a UTC Canvas timestamp into the device's local timezone using [locale].
String formatAssignmentDateTime(
  DateTime utc,
  DateTime now,
  String locale,
) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).add_Hm().format(local);
  }
  return DateFormat.yMMMd(locale).add_Hm().format(local);
}

/// Formats a numeric point or score value without unnecessary `.0` suffix.
String formatAssignmentPoints(double value) {
  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}

/// Formats a submission's score and/or letter grade against [pointsPossible].
String? formatSubmissionGrade(
  AppLocalizations l10n, {
  required double? score,
  required String? grade,
  required double? pointsPossible,
}) {
  final trimmedGrade = grade?.trim();
  final hasGrade = trimmedGrade != null && trimmedGrade.isNotEmpty;

  if (score != null) {
    final scoreText = formatAssignmentPoints(score);
    final base = pointsPossible != null
        ? l10n.assignmentScoreOutOf(
            scoreText,
            formatAssignmentPoints(pointsPossible),
          )
        : l10n.assignmentPoints(scoreText);
    if (hasGrade &&
        trimmedGrade != scoreText &&
        double.tryParse(trimmedGrade) != score) {
      return '$base ($trimmedGrade)';
    }
    return base;
  }

  if (hasGrade) {
    return trimmedGrade;
  }

  return null;
}

/// Maps `core` exceptions to localized user-facing error copy.
String localizedAssignmentError(AppLocalizations l10n, Object error) {
  return switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) =>
      l10n.errorServerRejected(statusCode),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorUnknown,
  };
}
