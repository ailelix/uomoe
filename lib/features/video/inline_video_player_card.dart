import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';

import 'fullscreen.dart';
import 'player_logic.dart';
import 'video_fullscreen.dart';
import 'video_labels.dart';
import 'video_playback_controller.dart';
import 'video_playback_coordinator.dart';
import 'video_player_view.dart';
import 'video_source.dart';

/// Rich-text video card that swaps itself for an inline player on tap.
///
/// Controllers are created only after the user taps. While a player is active
/// the card requests keep-alive so lazy list rebuilds do not restart playback.
class InlineVideoPlayerCard extends ConsumerStatefulWidget {
  const InlineVideoPlayerCard({
    super.key,
    required this.source,
    required this.thumbnail,
    required this.title,
    this.subtitle,
  });

  final VideoSource source;
  final Widget thumbnail;
  final String title;
  final String? subtitle;

  @override
  ConsumerState<InlineVideoPlayerCard> createState() =>
      _InlineVideoPlayerCardState();
}

class _InlineVideoPlayerCardState extends ConsumerState<InlineVideoPlayerCard>
    with AutomaticKeepAliveClientMixin {
  VideoPlaybackController? _controller;
  OverlayEntry? _fullscreenEntry;
  bool _isAutoFullscreen = false;
  bool _autoFullscreenSyncScheduled = false;
  final FocusNode _inlineFocusNode = FocusNode();
  late final VideoPlaybackCoordinator _coordinator;
  late final VideoFullscreenNotifier _fullscreenNotifier;

  @override
  bool get wantKeepAlive => _controller != null;

  bool get _isFullscreen => _fullscreenEntry != null;

  @override
  void initState() {
    super.initState();
    _coordinator = ref.read(videoPlaybackCoordinatorProvider);
    _fullscreenNotifier = ref.read(videoFullscreenProvider.notifier);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe to orientation changes so rotation triggers auto-fullscreen.
    MediaQuery.orientationOf(context);
    _scheduleAutoFullscreenSync();
  }

  @override
  void dispose() {
    _exitFullscreen(fromDispose: true);
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      _coordinator.deactivate(controller);
      controller.dispose();
    }
    _inlineFocusNode.dispose();
    super.dispose();
  }

  void _start() {
    if (_controller != null) return;
    final factory = ref.read(videoPlaybackControllerFactoryProvider);
    final controller = factory(
      widget.source,
      onLockedStudio: _handleLockedStudio,
    );
    controller.onPlaybackStarted = () => _coordinator.activate(controller);
    controller.addListener(_onControllerChanged);
    setState(() => _controller = controller);
    updateKeepAlive();
    unawaited(controller.initialize());
  }

  void _onControllerChanged() {
    _scheduleAutoFullscreenSync();
  }

  void _scheduleAutoFullscreenSync() {
    if (_autoFullscreenSyncScheduled) return;
    _autoFullscreenSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoFullscreenSyncScheduled = false;
      if (!mounted) return;
      final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      final action = resolveAutoFullscreen(
        isMobile: isMobileVideoPlatform,
        orientation: MediaQuery.orientationOf(context),
        isPlaying: _controller?.isPlaying ?? false,
        isFullscreen: _isFullscreen,
        isAutoFullscreen: _isAutoFullscreen,
        autoFullscreenAllowed: ref.read(autoFullscreenAllowedProvider),
      );
      switch (action) {
        case AutoFullscreenAction.enter:
          if (isCurrent) _enterFullscreen(automatic: true);
        case AutoFullscreenAction.exit:
          _handleAutoOverlayExit();
        case AutoFullscreenAction.none:
          break;
      }
    });
  }

  Future<void> _handleLockedStudio(StudioSource source) async {
    await openLinkTarget(
      context,
      ref,
      CanvasWeb(studioWebUrl(source.courseId, source.mediaId)),
    );
    if (mounted) _closePlayer();
  }

  void _closePlayer() {
    _exitFullscreen();
    final controller = _controller;
    if (controller == null) return;
    controller.removeListener(_onControllerChanged);
    _coordinator.deactivate(controller);
    setState(() => _controller = null);
    updateKeepAlive();
    controller.dispose();
  }

  void _enterFullscreen({bool automatic = false}) {
    final controller = _controller;
    if (controller == null || _fullscreenEntry != null) return;

    final entry = OverlayEntry(
      builder: (context) => _InlineFullscreenOverlay(
        controller: controller,
        onExit: _handleManualOverlayExit,
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    setState(() {
      _fullscreenEntry = entry;
      _isAutoFullscreen = automatic;
    });
    _fullscreenNotifier.set(true);
    unawaited(setAppFullscreen(true));
    controller.showControlsAndRestartTimer();
  }

  /// [fromDispose] defers the provider update: Riverpod forbids modifying
  /// providers during widget life-cycles such as `dispose`.
  void _exitFullscreen({bool fromDispose = false}) {
    final entry = _fullscreenEntry;
    if (entry == null) return;
    _fullscreenEntry = null;
    _isAutoFullscreen = false;
    entry.remove();
    if (fromDispose) {
      final notifier = _fullscreenNotifier;
      Future(() => notifier.set(false));
    } else {
      if (mounted) setState(() {});
      _fullscreenNotifier.set(false);
    }
    unawaited(setAppFullscreen(false));
  }

  void _handleManualOverlayExit() {
    if (!mounted) return;
    ref.read(autoFullscreenAllowedProvider.notifier).disable();
    _exitFullscreen();
    _inlineFocusNode.requestFocus();
  }

  void _handleAutoOverlayExit() {
    _exitFullscreen();
    if (mounted) _inlineFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = _controller;
    final child = controller != null
        ? _buildPlayer(controller)
        : _buildCard(context);
    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleManualOverlayExit();
      },
      child: child,
    );
  }

  Widget _buildPlayer(VideoPlaybackController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Card.outlined(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: VideoPlayerView(
              controller: controller,
              focusNode: _inlineFocusNode,
              showDownloadAction: true,
              onToggleFullscreen: _enterFullscreen,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final subtitle = widget.subtitle?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Card.outlined(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _start,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.thumbnail,
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: Color(0x99000000),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.play_circle_outline,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title.isEmpty
                                  ? videoKindLabel(l10n, widget.source)
                                  : widget.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineFullscreenOverlay extends StatelessWidget {
  const _InlineFullscreenOverlay({
    required this.controller,
    required this.onExit,
  });

  final VideoPlaybackController controller;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: VideoPlayerView(
        controller: controller,
        isFullscreen: true,
        autofocus: true,
        showDownloadAction: true,
        onToggleFullscreen: onExit,
        onExitFullscreen: onExit,
      ),
    );
  }
}
