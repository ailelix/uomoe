import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/messages/messages_providers.dart';
import 'package:uomoe/features/notifications/notification_controller.dart';
import 'package:uomoe/features/onboarding/optional_features.dart';
import 'package:uomoe/features/update/update_checker.dart';
import 'package:uomoe/features/video/video_fullscreen.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/window_size.dart';

export 'package:uomoe/features/messages/messages_providers.dart'
    show messagesBadgeCountProvider;

/// Adaptive top-level navigation shell switching between bottom [NavigationBar]
/// (`compact`) and side [NavigationRail] (`medium` / `expanded`) per spec §5.4
/// and §6.2.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _signingIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(runLaunchUpdateCheck(context, ref));
      _startNotificationsIfEnabled();
    });
  }

  /// The controller is only created once notifications are on, so builds
  /// without Canvas wiring (and users who never enable them) pay nothing.
  void _startNotificationsIfEnabled() {
    if (!ref.read(appSettingsProvider).notificationsEnabled) return;
    unawaited(
      ref
          .read(notificationControllerProvider)
          .start(enabled: true, userId: ref.read(notificationUserIdProvider)()),
    );
  }

  Future<void> _handleSignInAgain() async {
    if (_signingIn) return;
    setState(() => _signingIn = true);
    try {
      await ref.read(canvasAuthProvider).login();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible
      // for the user to retry.
    } finally {
      if (mounted) {
        setState(() => _signingIn = false);
      }
    }
  }

  void _onDestinationSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  Widget _messagesIcon(IconData icon, int badgeCount) {
    final iconWidget = Icon(icon);
    if (badgeCount <= 0) return iconWidget;
    return Badge.count(count: badgeCount, child: iconWidget);
  }

  void _refreshActive() {
    final scope = refreshBranchForLocation(GoRouterState.of(context).uri.path);
    unawaited(ref.read(refreshRegistryProvider).refreshActive(scope));
  }

  Widget _withRefreshShortcuts(Widget child) {
    if (!isDesktopRefreshPlatform()) return child;
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f5): _refreshActive,
        SingleActivator(LogicalKeyboardKey.keyR, control: !isMac, meta: isMac):
            _refreshActive,
      },
      child: Focus(autofocus: true, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      appSettingsProvider.select((s) => s.notificationsEnabled),
      (_, enabled) {
        if (enabled) _startNotificationsIfEnabled();
      },
    );
    final l10n = AppLocalizations.of(context)!;
    final windowClass = windowClassFor(MediaQuery.sizeOf(context).width);
    final badgeCount = ref.watch(messagesBadgeCountProvider);
    final videoFullscreen = ref.watch(videoFullscreenProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (state) => state);
    final showNeedsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;
    final bookingEnabled = ref
        .watch(appSettingsProvider)
        .enabledFeatures
        .contains(kResourceBookerFeatureId);
    final branchOrder = bookingEnabled
        ? const [0, 1, 2, 3, 4]
        : const [0, 1, 2, 4];
    final visibleIndex = branchOrder.indexOf(
      widget.navigationShell.currentIndex,
    );
    final selectedIndex = visibleIndex < 0 ? 0 : visibleIndex;

    // The video player fills the window: no rail, bottom bar, or banners.
    if (videoFullscreen) {
      return Scaffold(body: widget.navigationShell);
    }

    final body = Column(
      children: [
        if (showNeedsLoginBanner)
          SafeArea(
            bottom: false,
            child: NeedsLoginBanner(
              onSignIn: _handleSignInAgain,
              isLoading: _signingIn,
            ),
          ),
        Expanded(child: widget.navigationShell),
      ],
    );

    if (windowClass == WindowClass.compact) {
      return _withRefreshShortcuts(
        Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) =>
                _onDestinationSelected(branchOrder[index]),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.checklist),
                label: l10n.navTodo,
              ),
              NavigationDestination(
                icon: const Icon(Icons.school_outlined),
                selectedIcon: const Icon(Icons.school),
                label: l10n.navCourses,
              ),
              NavigationDestination(
                icon: _messagesIcon(Icons.forum_outlined, badgeCount),
                selectedIcon: _messagesIcon(Icons.forum, badgeCount),
                label: l10n.navMessages,
              ),
              if (bookingEnabled)
                NavigationDestination(
                  icon: const Icon(Icons.meeting_room_outlined),
                  selectedIcon: const Icon(Icons.meeting_room),
                  label: l10n.navBooking,
                ),
              NavigationDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings),
                label: l10n.navSettings,
              ),
            ],
          ),
        ),
      );
    }

    return _withRefreshShortcuts(
      Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) =>
                  _onDestinationSelected(branchOrder[index]),
              labelType: NavigationRailLabelType.all,
              destinations: [
                NavigationRailDestination(
                  icon: const Icon(Icons.checklist),
                  label: Text(l10n.navTodo),
                ),
                NavigationRailDestination(
                  icon: const Icon(Icons.school_outlined),
                  selectedIcon: const Icon(Icons.school),
                  label: Text(l10n.navCourses),
                ),
                NavigationRailDestination(
                  icon: _messagesIcon(Icons.forum_outlined, badgeCount),
                  selectedIcon: _messagesIcon(Icons.forum, badgeCount),
                  label: Text(l10n.navMessages),
                ),
                if (bookingEnabled)
                  NavigationRailDestination(
                    icon: const Icon(Icons.meeting_room_outlined),
                    selectedIcon: const Icon(Icons.meeting_room),
                    label: Text(l10n.navBooking),
                  ),
                NavigationRailDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings),
                  label: Text(l10n.navSettings),
                ),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
