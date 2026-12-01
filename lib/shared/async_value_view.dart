import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'state_views.dart';

/// Unified rendering for Riverpod [AsyncValue] states per spec §6.9:
///
/// - Initial loading (no value) → skeleton placeholder ([SkeletonListView])
/// - Error without cached value → [ErrorState] with Retry (plus
///   [NeedsLoginBanner] when [onSignIn] is provided for [NeedsLoginException])
/// - Cached/loaded data → [data], optionally preceded by a thin top
///   [LinearProgressIndicator] while refreshing, an [OfflineChip] when offline,
///   or a [NeedsLoginBanner] when [NeedsLoginException] occurs during refresh.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.isRefreshing = false,
    this.cachedAt,
    this.onSignIn,
    this.loading,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Future<void> Function()? onRetry;
  final bool isRefreshing;
  final DateTime? cachedAt;
  final VoidCallback? onSignIn;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) {
      final showRefreshing =
          isRefreshing || value.isRefreshing || value.isReloading;
      final error = value.hasError ? value.error : null;

      return Column(
        children: [
          if (showRefreshing) const LinearProgressIndicator(minHeight: 2),
          if (error is NeedsLoginException && onSignIn != null)
            NeedsLoginBanner(onSignIn: onSignIn),
          if (error is OfflineException) OfflineChip(updatedAt: cachedAt),
          Expanded(child: data(value.requireValue)),
        ],
      );
    }

    if (value.hasError) {
      final error = value.error!;
      if (error is NeedsLoginException && onSignIn != null) {
        return Column(
          children: [
            NeedsLoginBanner(onSignIn: onSignIn),
            Expanded(
              child: ErrorState(
                error: error,
                onRetry: onRetry == null ? null : () => onRetry!(),
              ),
            ),
          ],
        );
      }
      return ErrorState(
        error: error,
        onRetry: onRetry == null ? null : () => onRetry!(),
      );
    }

    return loading ?? const SkeletonListView();
  }
}
