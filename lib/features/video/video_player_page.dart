import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:video_player/video_player.dart';

import 'fullscreen.dart';
import 'player_controls.dart';
import 'player_logic.dart';
import 'video_prefs.dart';

/// Native lecture video player page at `/video/:videoId`.
class VideoPlayerPage extends ConsumerStatefulWidget {
  const VideoPlayerPage({super.key, required this.videoId});

  final String videoId;

  @override
  ConsumerState<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends ConsumerState<VideoPlayerPage> {
  static const _autoHideDelay = Duration(seconds: 3);
  static const _progressSaveInterval = Duration(seconds: 5);

  late final FocusNode _focusNode;
  late final LectureVideoApi _api;
  late final VideoPrefs _prefs;

  VideoPlayerController? _controller;
  LectureVideo? _video;
  bool _loading = true;
  bool _hasError = false;
  bool _retried = false;
  bool _reResolving = false;

  bool _isFullscreen = false;
  bool _controlsVisible = true;
  bool _captionsAvailable = false;
  bool _captionsEnabled = false;
  bool _captionsLoaded = false;
  double _speed = 1.0;
  double _volume = 1.0;
  double _lastNonZeroVolume = 1.0;

  Duration? _pendingSeekPosition;
  bool _wantsToPlay = true;

  PointerDeviceKind? _lastTapKind;
  PointerDeviceKind? _lastDoubleTapKind;
  Offset _lastDoubleTapPosition = Offset.zero;

  Timer? _hideTimer;
  Timer? _progressTimer;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _api = ref.read(lectureVideoApiProvider);
    _prefs = ref.read(videoPrefsProvider);
    _speed = _prefs.speed;
    _captionsEnabled = _prefs.captions;
    if (isDesktopVideoPlatform) {
      _volume = _prefs.volume;
      if (_volume > 0) _lastNonZeroVolume = _volume;
    }

    _progressTimer = Timer.periodic(_progressSaveInterval, (_) {
      final controller = _controller;
      if (controller != null && controller.value.isPlaying) {
        _saveProgress();
      }
    });

    unawaited(_loadVideo());
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _progressTimer?.cancel();
    _saveProgress();
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    _focusNode.dispose();
    if (_isFullscreen) {
      unawaited(setAppFullscreen(false));
    }
    super.dispose();
  }

  Future<void> _loadVideo() async {
    final oldController = _controller;
    if (oldController != null) {
      oldController.removeListener(_onControllerChanged);
      _controller = null;
      await oldController.dispose();
    }

    if (!mounted) return;
    setState(() {
      _loading = true;
      _hasError = false;
      _reResolving = false;
      _captionsLoaded = false;
    });

    try {
      final video = await _api.resolve(widget.videoId);
      if (!mounted) return;

      final controller = VideoPlayerController.networkUrl(video.streamUrl);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      await controller.setPlaybackSpeed(_speed);
      if (isDesktopVideoPlatform) {
        await controller.setVolume(_volume);
      }

      final seekPos = _pendingSeekPosition ?? _initialResumePosition(controller);
      _pendingSeekPosition = null;
      if (seekPos != null) {
        await controller.seekTo(seekPos);
      }

      final captionsUrl = video.captionsUrl;
      var captionsAvailable = captionsUrl != null;
      if (captionsAvailable && _captionsEnabled) {
        captionsAvailable = await _applyCaptions(controller, captionsUrl);
      }

      controller.addListener(_onControllerChanged);
      if (_wantsToPlay) {
        await controller.play();
      }

      if (!mounted) {
        controller.removeListener(_onControllerChanged);
        await controller.dispose();
        return;
      }

      setState(() {
        _video = video;
        _controller = controller;
        _captionsAvailable = captionsAvailable;
        _loading = false;
        _hasError = false;
      });
      _restartHideTimer();
    } catch (_) {
      if (!mounted) return;
      await _handleFailure();
    }
  }

  Duration? _initialResumePosition(VideoPlayerController controller) {
    final saved = _prefs.progress(widget.videoId);
    if (saved == null) return null;
    return resumePosition(
      saved: saved.position,
      duration: controller.value.duration,
    );
  }

  Future<bool> _applyCaptions(
    VideoPlayerController controller,
    Uri captionsUrl,
  ) async {
    try {
      final vttText = await _api.captions(captionsUrl);
      if (!mounted) return false;
      await controller.setClosedCaptionFile(
        Future.value(WebVTTCaptionFile(vttText)),
      );
      _captionsLoaded = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  void _onControllerChanged() {
    final controller = _controller;
    if (controller == null || !mounted) return;

    if (controller.value.hasError && !_reResolving && !_loading) {
      _reResolving = true;
      _pendingSeekPosition = controller.value.position;
      unawaited(_handleFailure());
      return;
    }

    if (!controller.value.isPlaying) {
      _hideTimer?.cancel();
      if (!_controlsVisible) {
        setState(() => _controlsVisible = true);
        return;
      }
    }

    setState(() {});
  }

  Future<void> _handleFailure() async {
    if (shouldReResolve(alreadyRetried: _retried)) {
      _retried = true;
      await _loadVideo();
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _hasError = true;
    });
  }

  void _saveProgress() {
    final controller = _controller;
    if (controller == null) return;
    final value = controller.value;
    if (!value.isInitialized || value.duration <= Duration.zero) return;

    if (isFinished(position: value.position, duration: value.duration)) {
      unawaited(_prefs.clearProgress(widget.videoId));
    } else {
      unawaited(
        _prefs.saveProgress(widget.videoId, value.position, value.duration),
      );
    }
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    if (!(_controller?.value.isPlaying ?? false)) {
      if (!_controlsVisible) {
        setState(() => _controlsVisible = true);
      }
      return;
    }
    _hideTimer = Timer(_autoHideDelay, () {
      if (!mounted) return;
      if (_controller?.value.isPlaying ?? false) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _showControlsAndRestartTimer() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _restartHideTimer();
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      _wantsToPlay = false;
      await controller.pause();
      _saveProgress();
      _hideTimer?.cancel();
      if (mounted) setState(() => _controlsVisible = true);
    } else {
      _wantsToPlay = true;
      await controller.play();
      _showControlsAndRestartTimer();
    }
  }

  Future<void> _seekTo(Duration target) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final clamped = seekTarget(target, Duration.zero, controller.value.duration);
    await controller.seekTo(clamped);
    _showControlsAndRestartTimer();
  }

  Future<void> _seekBy(Duration delta) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final target = seekTarget(
      controller.value.position,
      delta,
      controller.value.duration,
    );
    await controller.seekTo(target);
    _showControlsAndRestartTimer();
  }

  Future<void> _setVolume(double volume) async {
    final next = volume.clamp(0.0, 1.0).toDouble();
    if (next > 0) _lastNonZeroVolume = next;
    setState(() => _volume = next);
    await _controller?.setVolume(next);
    if (isDesktopVideoPlatform) {
      await _prefs.setVolume(next);
    }
  }

  Future<void> _toggleMute() async {
    if (_volume > 0) {
      _lastNonZeroVolume = _volume;
      await _setVolume(0.0);
    } else {
      await _setVolume(_lastNonZeroVolume > 0 ? _lastNonZeroVolume : 1.0);
    }
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _controller?.setPlaybackSpeed(speed);
    await _prefs.setSpeed(speed);
  }

  Future<void> _toggleCaptions() async {
    if (!_captionsAvailable) return;
    final controller = _controller;
    final captionsUrl = _video?.captionsUrl;
    if (controller == null || captionsUrl == null) return;

    final next = !_captionsEnabled;
    setState(() => _captionsEnabled = next);
    await _prefs.setCaptions(next);

    if (next && !_captionsLoaded) {
      final ok = await _applyCaptions(controller, captionsUrl);
      if (!ok && mounted) {
        setState(() {
          _captionsAvailable = false;
          _captionsEnabled = false;
        });
      }
    }
  }

  Future<void> _setFullscreen(bool on) async {
    if (_isFullscreen == on) return;
    setState(() => _isFullscreen = on);
    await setAppFullscreen(on);
    _showControlsAndRestartTimer();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final command = commandForKey(event.logicalKey);
    if (command == null) return KeyEventResult.ignored;
    if (command == PlayerCommand.exitFullscreen && !_isFullscreen) {
      return KeyEventResult.ignored;
    }

    _showControlsAndRestartTimer();
    switch (command) {
      case PlayerCommand.togglePlay:
        unawaited(_togglePlay());
      case PlayerCommand.seekBack:
        unawaited(_seekBy(-keyboardSeekStep));
      case PlayerCommand.seekForward:
        unawaited(_seekBy(keyboardSeekStep));
      case PlayerCommand.volumeUp:
        unawaited(_setVolume(stepVolume(_volume, 0.1)));
      case PlayerCommand.volumeDown:
        unawaited(_setVolume(stepVolume(_volume, -0.1)));
      case PlayerCommand.toggleMute:
        unawaited(_toggleMute());
      case PlayerCommand.toggleFullscreen:
        unawaited(_setFullscreen(!_isFullscreen));
      case PlayerCommand.exitFullscreen:
        unawaited(_setFullscreen(false));
      case PlayerCommand.toggleCaptions:
        unawaited(_toggleCaptions());
    }
    return KeyEventResult.handled;
  }

  void _toggleControlsFromTouch() {
    if (_controlsVisible && (_controller?.value.isPlaying ?? false)) {
      _hideTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControlsAndRestartTimer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = (_video?.title.isNotEmpty ?? false)
        ? _video!.title
        : l10n.lectureRecording;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: _isFullscreen
            ? null
            : AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                title: Text(title),
              ),
        body: _buildBody(l10n),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_hasError || _controller == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.white70,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.videoLoadFailed,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                    onPressed: () {
                      _retried = false;
                      _wantsToPlay = true;
                      unawaited(_loadVideo());
                      _focusNode.requestFocus();
                    },
                    child: Text(l10n.videoRetry),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      unawaited(
                        openLinkTarget(
                          context,
                          ref,
                          ExternalBrowser(
                            Uri.parse(
                              'https://video.manchester.ac.uk/embedded/${widget.videoId}',
                            ),
                          ),
                        ),
                      );
                    },
                    child: Text(l10n.videoOpenInBrowser),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller!;
    final value = controller.value;
    final aspectRatio = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;
    final showControls = _controlsVisible || !value.isPlaying;
    final captionText = value.caption.text.trim();
    final showCaption =
        _captionsEnabled && _captionsAvailable && captionText.isNotEmpty;

    return MouseRegion(
      onHover: (_) => _showControlsAndRestartTimer(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTapDown: (details) => _lastTapKind = details.kind,
                onTap: () {
                  if (_lastTapKind == PointerDeviceKind.mouse) {
                    unawaited(_togglePlay());
                  } else {
                    _toggleControlsFromTouch();
                  }
                },
                onDoubleTapDown: (details) {
                  _lastDoubleTapKind = details.kind;
                  _lastDoubleTapPosition = details.localPosition;
                },
                onDoubleTap: () {
                  if (_lastDoubleTapKind == PointerDeviceKind.mouse) return;
                  final delta =
                      _lastDoubleTapPosition.dx < constraints.maxWidth / 2
                          ? -buttonSeekStep
                          : buttonSeekStep;
                  unawaited(_seekBy(delta));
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
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: PlayerControls(
              value: value,
              visible: showControls,
              showVolume: isDesktopVideoPlatform,
              volume: _volume,
              speed: _speed,
              captionsAvailable: _captionsAvailable,
              captionsEnabled: _captionsEnabled,
              isFullscreen: _isFullscreen,
              onTogglePlay: () => unawaited(_togglePlay()),
              onSeekTo: (target) => unawaited(_seekTo(target)),
              onSeekBy: (delta) => unawaited(_seekBy(delta)),
              onVolumeChanged: (v) => unawaited(_setVolume(v)),
              onToggleMute: () => unawaited(_toggleMute()),
              onSpeedChanged: (s) => unawaited(_setSpeed(s)),
              onToggleCaptions: () => unawaited(_toggleCaptions()),
              onToggleFullscreen: () => unawaited(_setFullscreen(!_isFullscreen)),
              onUserInteraction: _showControlsAndRestartTimer,
              onRestoreFocus: () => _focusNode.requestFocus(),
            ),
          ),
        ],
      ),
    );
  }
}
