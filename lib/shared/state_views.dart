import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Formats a relative duration (e.g. "3 hours ago" / "3 小时前") using [l10n].
String formatRelativeTime(
  AppLocalizations l10n,
  DateTime timestamp, {
  DateTime? now,
}) {
  final diff = (now ?? DateTime.now()).difference(timestamp);
  if (diff.inSeconds < 60) {
    return l10n.relativeTimeJustNow;
  }
  if (diff.inMinutes < 60) {
    return l10n.relativeTimeMinutesAgo(diff.inMinutes);
  }
  if (diff.inHours < 24) {
    return l10n.relativeTimeHoursAgo(diff.inHours);
  }
  return l10n.relativeTimeDaysAgo(diff.inDays);
}

/// Top banner shown when the Canvas session has expired and interactive sign-in
/// is required (spec §6.9).
class NeedsLoginBanner extends StatelessWidget {
  const NeedsLoginBanner({
    super.key,
    required this.onSignIn,
    this.isLoading = false,
    this.title,
  });

  final VoidCallback? onSignIn;
  final bool isLoading;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: colorScheme.errorContainer,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: colorScheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title ?? l10n.needsLoginBannerTitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: isLoading ? null : onSignIn,
              child: Text(l10n.needsLoginBannerAction),
            ),
          ],
        ),
      ),
    );
  }
}

/// Centered empty-state view with a Material icon and localized message
/// (spec §6.9).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-page error view mapping the four `core` [CoreException] subtypes to
/// localized copy with an optional Retry button (spec §6.9).
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.error,
    this.onRetry,
  });

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final (IconData icon, String message) = switch (error) {
      NeedsLoginException() => (Icons.lock_outline, l10n.errorNeedsLogin),
      OfflineException() => (Icons.cloud_off, l10n.errorOffline),
      ServerRejectedException(:final statusCode) => (
        Icons.error_outline,
        l10n.errorServerRejected(statusCode),
      ),
      ServiceFailureException() => (
        Icons.cloud_off_outlined,
        l10n.errorServiceFailure,
      ),
      _ => (Icons.error_outline, l10n.errorUnknown),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact top chip indicating cached data is being shown while offline
/// (spec §6.9).
class OfflineChip extends StatelessWidget {
  const OfflineChip({
    super.key,
    this.updatedAt,
    this.now,
  });

  final DateTime? updatedAt;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final label = updatedAt == null
        ? l10n.offlineLabel
        : l10n.offlineUpdatedAt(formatRelativeTime(l10n, updatedAt!, now: now));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton placeholder rendered during initial load when no cache is available
/// (spec §6.9).
class SkeletonListView extends StatefulWidget {
  const SkeletonListView({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  State<SkeletonListView> createState() => _SkeletonListViewState();
}

class _SkeletonListViewState extends State<SkeletonListView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final opacity = 0.45 + 0.4 * _controller.value;
        return Opacity(
          opacity: opacity,
          child: ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: widget.itemCount,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (_, index) {
              return Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: baseColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 14,
                          width: index.isEven ? 200 : 160,
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 12,
                          width: index.isEven ? 130 : 220,
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
