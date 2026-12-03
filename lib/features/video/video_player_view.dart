import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:video_player/video_player.dart';

import 'fullscreen.dart';
import 'player_controls.dart';
import 'player_logic.dart';
import 'video_download_action.dart';
import 'video_playback_controller.dart';
import 'video_source.dart';

/// Shared video surface: video, gestures, captions, controls, and keyboard
/// shortcuts. The owning page or inline card supplies the controller so
/// fullscreen transitions never recreate it.
class VideoPlayerView extends ConsumerStatefulWidget {
  const VideoPlayerView({
    super.key,
    required this.controller,
    this.isFullscreen = false,
    this.autofocus = false,
    this.focusNode,
    this.showDownloadAction = false,
    this.onToggleFullscreen,
    this.onExitFullscreen,
  });

  final VideoPlaybackController controller;
  final bool isFullscreen;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool showDownloadAction;
  final VoidCallback? onToggleFullscreen;
  final VoidCallback? onExitFullscreen;

  @override
  ConsumerState<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends ConsumerState<VideoPlayerView> {
  FocusNode? _ownedFocusNode;
  PointerDeviceKind? _lastTapKind;
  PointerDeviceKind? _lastDoubleTapKind;
  Offset _lastDoubleTapPosition = Offset.zero;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  VideoPlaybackController get _controller => widget.controller;

  @override
  void dispose() {
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final command = commandForKey(event.logicalKey);
    if (command == null) return KeyEventResult.ignored;
    if (command == PlayerCommand.exitFullscreen && !widget.isFullscreen) {
      return KeyEventResult.ignored;
    }

    _controller.showControlsAndRestartTimer();
    switch (command) {
      case PlayerCommand.togglePlay:
        unawaited(_controller.togglePlay());
      case PlayerCommand.seekBack:
        unawaited(_controller.seekBy(-keyboardSeekStep));
      case PlayerCommand.seekForward:
        unawaited(_controller.seekBy(keyboardSeekStep));
      case PlayerCommand.volumeUp:
        unawaited(_controller.setVolume(stepVolume(_controller.volume, 0.1)));
      case PlayerCommand.volumeDown:
        unawaited(_controller.setVolume(stepVolume(_controller.volume, -0.1)));
      case PlayerCommand.toggleMute:
        unawaited(_controller.toggleMute());
      case PlayerCommand.toggleFullscreen:
        widget.onToggleFullscreen?.call();
      case PlayerCommand.exitFullscreen:
        widget.onExitFullscreen?.call();
      case PlayerCommand.toggleCaptions:
        unawaited(_controller.toggleCaptions());
    }
    return KeyEventResult.handled;
  }

  void _requestFocusAndShowControls() {
    _focusNode.requestFocus();
    _controller.showControlsAndRestartTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _handleKeyEvent,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => _buildSurface(context),
      ),
    );
  }

  Widget _buildSurface(BuildContext context) {
    final controller = _controller;
    if (controller.isCancelled) {
      return const ColoredBox(color: Colors.black);
    }
    if (controller.isLoading) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final video = controller.video;
    if (controller.hasError || video == null || controller.source == null) {
      return ColoredBox(color: Colors.black, child: _buildStatus(context));
    }

    final value = video.value;
    final aspectRatio = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;
    final showControls = controller.controlsVisible || !value.isPlaying;
    final captionText = value.caption.text.trim();
    final showCaption =
        controller.captionsEnabled &&
        controller.captionsAvailable &&
        captionText.isNotEmpty;

    return MouseRegion(
      onHover: (_) => controller.showControlsAndRestartTimer(),
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: VideoPlayer(video),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapDown: (details) {
                    _lastTapKind = details.kind;
                    _focusNode.requestFocus();
                  },
                  onTap: () {
                    if (_lastTapKind == PointerDeviceKind.mouse) {
                      unawaited(controller.togglePlay());
                    } else {
                      controller.toggleControlsFromTouch();
                    }
                  },
                  onDoubleTapDown: (details) {
                    _lastDoubleTapKind = details.kind;
                    _lastDoubleTapPosition = details.localPosition;
                  },
                  onDoubleTap: () {
                    if (_lastDoubleTapKind == PointerDeviceKind.mouse) {
                      return;
                    }
                    final delta =
                        _lastDoubleTapPosition.dx < constraints.maxWidth / 2
                        ? -buttonSeekStep
                        : buttonSeekStep;
                    unawaited(controller.seekBy(delta));
                  },
                );
              },
            ),
            if (showCaption)
              Positioned(
                left: 24,
                right: 24,
                bottom: showControls ? 112 : 24,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x99000000),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        captionText,
                        textAlign: TextAlign.center,
                        textScaler: MediaQuery.textScalerOf(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (widget.showDownloadAction)
              Positioned(
                top: 8,
                right: 8,
                child: IgnorePointer(
                  ignoring: !showControls,
                  child: AnimatedOpacity(
                    opacity: showControls ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Material(
                      color: const Color(0x66000000),
                      shape: const CircleBorder(),
                      child: VideoDownloadAction(
                        source: controller.source,
                        controller: controller,
                        iconColor: Colors.white,
                        onAfterAction: _focusNode.requestFocus,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: PlayerControls(
                value: value,
                visible: showControls,
                showVolume: isDesktopVideoPlatform,
                volume: controller.volume,
                speed: controller.speed,
                captionsAvailable: controller.captionsAvailable,
                captionsEnabled: controller.captionsEnabled,
                isFullscreen: widget.isFullscreen,
                onTogglePlay: () => unawaited(controller.togglePlay()),
                onSeekTo: (target) => unawaited(controller.seekTo(target)),
                onSeekBy: (delta) => unawaited(controller.seekBy(delta)),
                onVolumeChanged: (v) => unawaited(controller.setVolume(v)),
                onToggleMute: () => unawaited(controller.toggleMute()),
                onSpeedChanged: (s) => unawaited(controller.setSpeed(s)),
                onToggleCaptions: () => unawaited(controller.toggleCaptions()),
                onToggleFullscreen: widget.onToggleFullscreen ?? () {},
                onUserInteraction: _requestFocusAndShowControls,
                onRestoreFocus: _focusNode.requestFocus,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    final source = controller.source;
    final browserTarget = switch (source) {
      LectureSource(:final videoId) => ExternalBrowser(
        Uri.parse('https://video.manchester.ac.uk/embedded/$videoId'),
      ),
      StudioSource(:final courseId, :final mediaId) => CanvasWeb(
        studioWebUrl(courseId, mediaId),
      ),
      CanvasMediaSource(:final fileId) => CanvasWeb(canvasFileWebUrl(fileId)),
      null => null,
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white70, size: 48),
            const SizedBox(height: 16),
            Text(
              l10n.videoLoadFailed,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            if (source != null) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                    onPressed: () {
                      _focusNode.requestFocus();
                      unawaited(controller.retry());
                    },
                    child: Text(l10n.videoRetry),
                  ),
                  if (browserTarget != null)
                    OutlinedButton(
                      onPressed: () {
                        unawaited(openLinkTarget(context, ref, browserTarget));
                      },
                      child: Text(l10n.videoOpenInBrowser),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
