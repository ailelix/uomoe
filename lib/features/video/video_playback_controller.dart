// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:video_player/video_player.dart';

import 'fullscreen.dart';
import 'player_logic.dart';
import 'video_playback_coordinator.dart';
import 'video_prefs.dart';
import 'video_source.dart';

/// Creates a [VideoPlaybackController] wired to the app's video dependencies.
typedef VideoPlaybackControllerFactory = VideoPlaybackController Function(
  VideoSource? source, {
  Future<void> Function(StudioSource source)? onLockedStudio,
});

final videoPlaybackControllerFactoryProvider =
    Provider<VideoPlaybackControllerFactory>((ref) {
      return (source, {onLockedStudio}) => VideoPlaybackController(
        source: source,
        lectureApi: ref.read(lectureVideoApiProvider),
        studioApi: ref.read(canvasStudioApiProvider),
        filesApi: ref.read(canvasClientProvider).files,
        downloads: ref.read(videoDownloadStoreProvider),
        prefs: ref.read(videoPrefsProvider),
        onLockedStudio: onLockedStudio,
      );
    });

/// Owns one video's controller lifecycle, source resolution, preferences, and
/// playback state so page and inline players share identical behaviour.
class VideoPlaybackController extends ChangeNotifier
    implements VideoPlaybackSession {
  VideoPlaybackController({
    required this.source,
    required LectureVideoApi lectureApi,
    required CanvasStudioApi studioApi,
    required FilesApi filesApi,
    required VideoDownloadStore downloads,
    required VideoPrefs prefs,
    this.onLockedStudio,
  }) : _lectureApi = lectureApi,
       _studioApi = studioApi,
       _filesApi = filesApi,
       _downloads = downloads,
       _prefs = prefs {
    _speed = _prefs.speed;
    _captionsEnabled = _prefs.captions;
    if (isDesktopVideoPlatform) {
      _volume = _prefs.volume;
      if (_volume > 0) _lastNonZeroVolume = _volume;
    }
    _progressTimer = Timer.periodic(_progressSaveInterval, (_) {
      if (_video?.value.isPlaying ?? false) {
        saveProgress();
      }
    });
  }

  static const _autoHideDelay = Duration(seconds: 3);
  static const _progressSaveInterval = Duration(seconds: 5);

  final VideoSource? source;
  final Future<void> Function(StudioSource source)? onLockedStudio;
  final LectureVideoApi _lectureApi;
  final CanvasStudioApi _studioApi;
  final FilesApi _filesApi;
  final VideoDownloadStore _downloads;
  final VideoPrefs _prefs;

  /// Called whenever playback starts, used by inline players to pause others.
  VoidCallback? onPlaybackStarted;

  VideoPlayerController? _video;
  String _title = '';
  Future<String> Function()? _loadCaptionsText;
  bool _isLocal = false;
  bool _loading = true;
  bool _hasError = false;
  bool _cancelled = false;
  bool _retried = false;
  bool _reResolving = false;

  bool _controlsVisible = true;
  bool _captionsAvailable = false;
  bool _captionsEnabled = false;
  bool _captionsLoaded = false;
  double _speed = 1.0;
  double _volume = 1.0;
  double _lastNonZeroVolume = 1.0;

  Duration? _pendingSeekPosition;
  bool _wantsToPlay = true;
  bool _disposed = false;
  Completer<void>? _autoplayHold;

  Timer? _hideTimer;
  Timer? _progressTimer;

  VideoPlayerController? get video => _video;
  VideoPlayerValue? get value => _video?.value;
  String get title => _title;
  bool get isLocal => _isLocal;
  bool get isLoading => _loading;
  bool get hasError => _hasError;
  bool get isCancelled => _cancelled;
  bool get controlsVisible => _controlsVisible;
  bool get captionsAvailable => _captionsAvailable;
  bool get captionsEnabled => _captionsEnabled;
  double get speed => _speed;
  double get volume => _volume;
  bool get isPlaying => _video?.value.isPlaying ?? false;
  bool get isInitialized => _video?.value.isInitialized ?? false;

  /// Resolves the source and starts playback.
  ///
  /// Starting playback blocks the UI thread for ~100 ms on some platforms
  /// (fvp calls into the native player synchronously), so a page can pass
  /// [autoplayAfter] — e.g. its entrance transition — to keep that stall out
  /// of the animation. Loading starts right away either way.
  Future<void> initialize({Future<void>? autoplayAfter}) {
    if (autoplayAfter != null) {
      final hold = _autoplayHold = Completer<void>();
      void release([Object? _]) {
        if (!hold.isCompleted) hold.complete();
      }

      autoplayAfter.then(release, onError: release);
    }
    return _loadVideo();
  }

  /// Retries a failed load and keeps autoplay enabled.
  Future<void> retry() {
    _retried = false;
    _wantsToPlay = true;
    return _loadVideo();
  }

  Future<void> _loadVideo() async {
    if (_disposed) return;

    final oldController = _video;
    if (oldController != null) {
      oldController.removeListener(_onControllerChanged);
      _video = null;
      await oldController.dispose();
    }

    final source = this.source;
    if (source == null) {
      _loading = false;
      _hasError = true;
      _notify();
      return;
    }

    _loading = true;
    _hasError = false;
    _reResolving = false;
    _cancelled = false;
    _captionsLoaded = false;
    _isLocal = false;
    _loadCaptionsText = null;
    _notify();

    // A controller created below is only owned by [_video] after it has been
    // initialized and wired up. Until then it must be disposed on every exit
    // path, including cancellation and initialize/setSpeed/seek failures.
    VideoPlayerController? pending;
    try {
      final local = await _downloads.find(source.downloadKey);
      if (_disposed) return;

      final String title;
      final VideoPlayerController controller;
      final Future<String> Function()? loadCaptions;
      final bool isLocal;

      if (local != null) {
        isLocal = true;
        title = local.title;
        controller = VideoPlayerController.file(local.video);
        final captionsFile = local.captions;
        loadCaptions = captionsFile == null
            ? null
            : () => captionsFile.readAsString();
      } else {
        isLocal = false;
        switch (source) {
          case LectureSource(:final videoId):
            final video = await _lectureApi.resolve(videoId);
            if (_disposed) return;
            title = video.title;
            controller = VideoPlayerController.networkUrl(video.streamUrl);
            final captionsUrl = video.captionsUrl;
            loadCaptions = captionsUrl == null
                ? null
                : () => _lectureApi.captions(captionsUrl);

          case StudioSource(:final courseId, :final mediaId):
            final video = await _studioApi.resolve(courseId, mediaId);
            if (_disposed) return;
            if (video.locked) {
              await onLockedStudio?.call(source);
              if (_disposed) return;
              _loading = false;
              _cancelled = true;
              _notify();
              return;
            }
            title = video.title;
            controller = VideoPlayerController.networkUrl(video.streamUrl);
            final captionsUrl = video.captionsUrl;
            loadCaptions = captionsUrl == null
                ? null
                : () => _studioApi.captionsVtt(captionsUrl);

          case CanvasMediaSource(:final fileId):
            final video = await _filesApi.resolveVideo(fileId);
            if (_disposed) return;
            title = video.title;
            controller = VideoPlayerController.networkUrl(video.url);
            loadCaptions = null;
        }
      }

      pending = controller;
      _isLocal = isLocal;
      await controller.initialize();
      if (_disposed) return;

      await controller.setPlaybackSpeed(_speed);
      if (isDesktopVideoPlatform) {
        await controller.setVolume(_volume);
      }

      final seekPos =
          _pendingSeekPosition ?? _initialResumePosition(controller, source);
      _pendingSeekPosition = null;
      if (seekPos != null) {
        await controller.seekTo(seekPos);
      }

      var captionsAvailable = loadCaptions != null;
      if (loadCaptions != null && _captionsEnabled) {
        captionsAvailable = await _applyCaptions(controller, loadCaptions);
      }

      controller.addListener(_onControllerChanged);
      _video = controller;
      // Ownership transferred: [_video] is disposed by [dispose].
      pending = null;
      _title = title;
      _loadCaptionsText = loadCaptions;
      _captionsAvailable = captionsAvailable;
      _loading = false;
      _hasError = false;

      final hold = _autoplayHold;
      if (_wantsToPlay && hold != null) {
        await hold.future;
        // Disposed meanwhile: [dispose] has already released [controller].
        if (_disposed) return;
      }
      if (_wantsToPlay) {
        onPlaybackStarted?.call();
        await controller.play();
      }

      if (_disposed) {
        controller.removeListener(_onControllerChanged);
        _video = null;
        await controller.dispose();
        return;
      }

      _notify();
      _restartHideTimer();
    } catch (_) {
      final orphan = pending;
      pending = null;
      if (orphan != null) {
        await orphan.dispose();
      }
      if (_disposed) return;
      await _handleFailure();
    } finally {
      final orphan = pending;
      pending = null;
      if (orphan != null) {
        await orphan.dispose();
      }
    }
  }

  Duration? _initialResumePosition(
    VideoPlayerController controller,
    VideoSource source,
  ) {
    final saved = _prefs.progress(source.progressKey);
    if (saved != null) {
      return resumePosition(
        saved: saved.position,
        duration: controller.value.duration,
      );
    }
    final duration = controller.value.duration;
    if (source.startAt > Duration.zero &&
        duration > Duration.zero &&
        source.startAt < duration) {
      return source.startAt;
    }
    return null;
  }

  Future<bool> _applyCaptions(
    VideoPlayerController controller,
    Future<String> Function() loadCaptions,
  ) async {
    try {
      final vttText = await loadCaptions();
      if (_disposed) return false;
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
    final controller = _video;
    if (controller == null || _disposed) return;

    if (controller.value.hasError && !_reResolving && !_loading) {
      _reResolving = true;
      _pendingSeekPosition = controller.value.position;
      unawaited(_handleFailure());
      return;
    }

    if (!controller.value.isPlaying) {
      _hideTimer?.cancel();
      if (!_controlsVisible) {
        _controlsVisible = true;
        _notify();
        return;
      }
    }

    _notify();
  }

  Future<void> _handleFailure() async {
    if (!_isLocal &&
        source != null &&
        shouldReResolve(alreadyRetried: _retried)) {
      _retried = true;
      await _loadVideo();
      return;
    }
    if (_disposed) return;
    _loading = false;
    _hasError = true;
    _notify();
  }

  /// Persists the current position unless the video is effectively finished.
  void saveProgress() {
    final source = this.source;
    final controller = _video;
    if (source == null || controller == null) return;
    final value = controller.value;
    if (!value.isInitialized || value.duration <= Duration.zero) return;

    if (isFinished(position: value.position, duration: value.duration)) {
      unawaited(_prefs.clearProgress(source.progressKey));
    } else {
      unawaited(
        _prefs.saveProgress(source.progressKey, value.position, value.duration),
      );
    }
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    if (!(_video?.value.isPlaying ?? false)) {
      if (!_controlsVisible) {
        _controlsVisible = true;
        _notify();
      }
      return;
    }
    _hideTimer = Timer(_autoHideDelay, () {
      if (_disposed) return;
      if (_video?.value.isPlaying ?? false) {
        _controlsVisible = false;
        _notify();
      }
    });
  }

  /// Shows the controls and restarts the auto-hide timer.
  void showControlsAndRestartTimer() {
    if (!_controlsVisible) {
      _controlsVisible = true;
      _notify();
    }
    _restartHideTimer();
  }

  void toggleControlsFromTouch() {
    if (_controlsVisible && (_video?.value.isPlaying ?? false)) {
      _hideTimer?.cancel();
      _controlsVisible = false;
      _notify();
    } else {
      showControlsAndRestartTimer();
    }
  }

  Future<void> togglePlay() async {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      _wantsToPlay = false;
      await controller.pause();
      saveProgress();
      _hideTimer?.cancel();
      _controlsVisible = true;
      _notify();
    } else {
      _wantsToPlay = true;
      onPlaybackStarted?.call();
      await controller.play();
      showControlsAndRestartTimer();
    }
  }

  Future<void> seekTo(Duration target) async {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    final clamped = seekTarget(
      target,
      Duration.zero,
      controller.value.duration,
    );
    await controller.seekTo(clamped);
    showControlsAndRestartTimer();
  }

  Future<void> seekBy(Duration delta) async {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    final target = seekTarget(
      controller.value.position,
      delta,
      controller.value.duration,
    );
    await controller.seekTo(target);
    showControlsAndRestartTimer();
  }

  Future<void> setVolume(double volume) async {
    final next = volume.clamp(0.0, 1.0).toDouble();
    if (next > 0) _lastNonZeroVolume = next;
    _volume = next;
    _notify();
    await _video?.setVolume(next);
    if (isDesktopVideoPlatform) {
      await _prefs.setVolume(next);
    }
  }

  Future<void> toggleMute() async {
    if (_volume > 0) {
      _lastNonZeroVolume = _volume;
      await setVolume(0.0);
    } else {
      await setVolume(_lastNonZeroVolume > 0 ? _lastNonZeroVolume : 1.0);
    }
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    _notify();
    await _video?.setPlaybackSpeed(speed);
    await _prefs.setSpeed(speed);
  }

  Future<void> toggleCaptions() async {
    if (!_captionsAvailable) return;
    final controller = _video;
    final loadCaptions = _loadCaptionsText;
    if (controller == null || loadCaptions == null) return;

    final next = !_captionsEnabled;
    _captionsEnabled = next;
    _notify();
    await _prefs.setCaptions(next);

    if (next && !_captionsLoaded) {
      final ok = await _applyCaptions(controller, loadCaptions);
      if (!ok && !_disposed) {
        _captionsAvailable = false;
        _captionsEnabled = false;
        _notify();
      }
    }
  }

  @override
  void pauseForOtherPlayer() {
    _wantsToPlay = false;
    final controller = _video;
    if (controller == null || !controller.value.isPlaying) return;
    unawaited(controller.pause());
    saveProgress();
    _hideTimer?.cancel();
    _controlsVisible = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    final hold = _autoplayHold;
    if (hold != null && !hold.isCompleted) hold.complete();
    _hideTimer?.cancel();
    _progressTimer?.cancel();
    saveProgress();
    final controller = _video;
    _video = null;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    super.dispose();
  }
}
