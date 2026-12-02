import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';

/// Whether the app should use an AppBar refresh button and keyboard shortcuts
/// instead of pull-to-refresh.
bool isDesktopRefreshPlatform({TargetPlatform? platform, bool isWeb = kIsWeb}) {
  if (isWeb) return false;
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
  };
}

/// Returns the shell branch scope of [location] for refresh shortcut routing.
String refreshBranchForLocation(String location) {
  final segments = Uri.tryParse(location)?.pathSegments ?? const [];
  return segments.isEmpty ? '' : segments.first;
}

typedef RefreshCallback = Future<void> Function();

/// Registers the refresh callback of each visible refreshable pane.
///
/// Scoped by top-level branch so an inactive branch kept alive by the shell
/// cannot answer shortcuts for the visible one.
///
/// A plain mutable object rather than a `Notifier`: panes register from
/// `didChangeDependencies` / `dispose`, where Riverpod forbids modifying
/// provider state, and nothing needs to rebuild when registrations change.
class RefreshRegistry {
  final Map<String, List<RefreshCallback>> _callbacks = {};

  /// Registered callbacks for [scope], oldest first (empty when none).
  List<RefreshCallback> callbacksFor(String scope) =>
      List.unmodifiable(_callbacks[scope] ?? const <RefreshCallback>[]);

  /// Whether no pane is registered in any scope.
  bool get isEmpty => _callbacks.isEmpty;

  void register(String scope, RefreshCallback callback) {
    final current = _callbacks.putIfAbsent(scope, () => []);
    if (current.any((existing) => identical(existing, callback))) return;
    current.add(callback);
  }

  void unregister(String scope, RefreshCallback callback) {
    final current = _callbacks[scope];
    if (current == null) return;
    current.removeWhere((existing) => identical(existing, callback));
    if (current.isEmpty) _callbacks.remove(scope);
  }

  /// Refreshes the most recently registered pane in [scope].
  Future<void> refreshActive(String scope) async {
    final callbacks = _callbacks[scope];
    if (callbacks == null || callbacks.isEmpty) return;
    await callbacks.last();
  }
}

final refreshRegistryProvider = Provider<RefreshRegistry>(
  (ref) => RefreshRegistry(),
);

/// Pull-to-refresh on mobile; plain content on desktop.
///
/// Also registers [onRefresh] as the current pane's shortcut target.
class PlatformRefresh extends ConsumerStatefulWidget {
  const PlatformRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  ConsumerState<PlatformRefresh> createState() => _PlatformRefreshState();
}

class _PlatformRefreshState extends ConsumerState<PlatformRefresh> {
  late final RefreshCallback _registered = _refresh;
  // Cached because `ref` must not be used in dispose (Riverpod 3).
  late final RefreshRegistry _registry = ref.read(refreshRegistryProvider);
  String? _scope;

  Future<void> _refresh() => widget.onRefresh();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden routes in the same navigator must not answer shortcuts.
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final scope = isCurrent
        ? refreshBranchForLocation(GoRouterState.of(context).uri.path)
        : null;
    if (scope == _scope) return;
    if (_scope != null) _registry.unregister(_scope!, _registered);
    _scope = scope;
    if (scope != null) _registry.register(scope, _registered);
  }

  @override
  void dispose() {
    final scope = _scope;
    if (scope != null) {
      _registry.unregister(scope, _registered);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isDesktopRefreshPlatform()) return widget.child;
    return RefreshIndicator(onRefresh: widget.onRefresh, child: widget.child);
  }
}

/// Desktop-only AppBar refresh button with an in-flight spinner.
///
/// Renders nothing on mobile, where pull-to-refresh remains.
class RefreshButton extends StatefulWidget {
  const RefreshButton({super.key, required this.onRefresh, this.color});

  final RefreshCallback onRefresh;
  final Color? color;

  @override
  State<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends State<RefreshButton> {
  bool _running = false;

  Future<void> _run() async {
    if (_running) return;
    setState(() => _running = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktopRefreshPlatform()) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      color: widget.color,
      tooltip: l10n.refresh,
      onPressed: _running ? null : () => unawaited(_run()),
      icon: _running
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh),
    );
  }
}
