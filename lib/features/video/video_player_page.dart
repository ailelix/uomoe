import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/local_file_actions.dart';

import 'fullscreen.dart';
import 'video_download_action.dart';
import 'video_downloads.dart';
import 'video_fullscreen.dart';
import 'video_labels.dart';
import 'video_playback_controller.dart';
import 'video_player_view.dart';
import 'video_source.dart';

/// Standalone video player page for lecture recordings, Canvas Studio embeds,
/// and locally downloaded videos.
///
/// The reusable playback UI lives in [VideoPlayerView]; this page adds the
/// AppBar, page-level fullscreen, title, and module Previous/Next bar.
class VideoPlayerPage extends ConsumerStatefulWidget {
  const VideoPlayerPage({
    super.key,
    required this.source,
    this.courseId,
    this.moduleItemId,
  });

  final VideoSource? source;

  /// Course that owns the video, when opened from course content.
  final int? courseId;

  /// Module item that linked here, used for Previous/Next navigation.
  final int? moduleItemId;

  @override
  ConsumerState<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends ConsumerState<VideoPlayerPage> {
  late final VideoPlaybackController _controller;
  late final FocusNode _focusNode;
  // Cached because `ref` must not be used in dispose (Riverpod 3).
  late final VideoFullscreenNotifier _fullscreenNotifier;

  String _title = '';
  bool _isFullscreen = false;

  /// Completes once the page has finished sliding in; playback starts then
  /// so the native player's start-up stall does not hitch the transition.
  final Completer<void> _entered = Completer<void>();
  Animation<double>? _routeAnimation;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _fullscreenNotifier = ref.read(videoFullscreenProvider.notifier);
    _controller = ref.read(videoPlaybackControllerFactoryProvider)(
      widget.source,
      onLockedStudio: _handleLockedStudio,
    );
    _controller.addListener(_onControllerChanged);
    unawaited(_controller.initialize(autoplayAfter: _entered.future));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered.isCompleted || _routeAnimation != null) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      _entered.complete();
      return;
    }
    _routeAnimation = animation..addStatusListener(_onRouteAnimationStatus);
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (status.isAnimating) return;
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _routeAnimation = null;
    if (!_entered.isCompleted) _entered.complete();
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _focusNode.dispose();
    if (_isFullscreen) {
      // Deferred: Riverpod forbids modifying providers inside `dispose`.
      final notifier = _fullscreenNotifier;
      Future(() => notifier.set(false));
      unawaited(setAppFullscreen(false));
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (_controller.title != _title) {
      setState(() => _title = _controller.title);
    }
  }

  Future<void> _handleLockedStudio(StudioSource source) async {
    await openLinkTarget(
      context,
      ref,
      CanvasWeb(studioWebUrl(source.courseId, source.mediaId)),
    );
    if (mounted) context.pop();
  }

  Future<void> _setFullscreen(bool on) async {
    if (_isFullscreen == on) return;
    setState(() => _isFullscreen = on);
    ref.read(videoFullscreenProvider.notifier).set(on);
    await setAppFullscreen(on);
    _controller.showControlsAndRestartTimer();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final source = widget.source;
    final fallbackTitle = videoKindLabel(l10n, source);
    final title = _title.isNotEmpty ? _title : fallbackTitle;

    return Scaffold(
      appBar: _isFullscreen
          ? null
          : AppBar(
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                VideoDownloadAction(
                  source: source,
                  controller: _controller,
                  onAfterAction: _focusNode.requestFocus,
                ),
              ],
            ),
      body: _isFullscreen
          ? _buildFullscreenBody()
          : _buildEmbeddedBody(l10n, title),
    );
  }

  Widget _buildEmbeddedBody(AppLocalizations l10n, String title) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final source = widget.source;
    final subtitle = videoKindLabel(l10n, source);
    final downloaded = source == null || !canRevealInFileManager()
        ? null
        : ref
              .watch(downloadedVideosProvider)
              .asData
              ?.value
              .where((v) => v.key == source.downloadKey)
              .firstOrNull;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: VideoPlayerView(
                    controller: _controller,
                    focusNode: _focusNode,
                    autofocus: true,
                    onToggleFullscreen: () => _setFullscreen(!_isFullscreen),
                    onExitFullscreen: () => _setFullscreen(false),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (downloaded != null) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton.icon(
                          onPressed: () async {
                            final ok = await revealInFileManager(
                              downloaded.video,
                            );
                            if (ok || !mounted) return;
                            ScaffoldMessenger.maybeOf(context)
                              ?..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(l10n.fileShowInFolderFailed),
                                ),
                              );
                          },
                          icon: const Icon(Icons.folder_open_outlined),
                          label: Text(l10n.fileShowInFolder),
                        ),
                      ),
                    ],
                    if (widget.courseId != null &&
                        widget.moduleItemId != null) ...[
                      const SizedBox(height: 12),
                      ModuleSequenceBar(
                        courseId: widget.courseId!,
                        moduleItemId: widget.moduleItemId,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullscreenBody() {
    return ColoredBox(
      color: Colors.black,
      child: SizedBox.expand(
        child: VideoPlayerView(
          controller: _controller,
          focusNode: _focusNode,
          isFullscreen: true,
          autofocus: true,
          showDownloadAction: true,
          onToggleFullscreen: () => _setFullscreen(false),
          onExitFullscreen: () => _setFullscreen(false),
        ),
      ),
    );
  }
}
