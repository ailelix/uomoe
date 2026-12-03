import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/local_file_actions.dart';

import 'video_downloads.dart';
import 'video_playback_controller.dart';
import 'video_source.dart';

/// Download / cancel / downloaded action shared by the page AppBar and inline
/// player overlays.
class VideoDownloadAction extends ConsumerWidget {
  const VideoDownloadAction({
    super.key,
    required this.source,
    required this.controller,
    this.iconColor,
    this.onAfterAction,
  });

  final VideoSource? source;
  final VideoPlaybackController controller;
  final Color? iconColor;
  final VoidCallback? onAfterAction;

  Future<void> _startDownload(
    BuildContext context,
    WidgetRef ref,
    VideoSource source,
    AppLocalizations l10n,
  ) async {
    final fallbackTitle = source is StudioSource
        ? l10n.studioVideo
        : l10n.lectureRecording;
    final title = controller.title.isNotEmpty
        ? controller.title
        : fallbackTitle;
    try {
      await ref.read(videoDownloadsProvider.notifier).start(source, title);
    } catch (_) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.videoDownloadFailed)));
    }
  }

  Future<void> _share(
    BuildContext anchor,
    DownloadedVideo downloaded,
    AppLocalizations l10n,
  ) async {
    final title = controller.title.isNotEmpty
        ? controller.title
        : downloaded.title;
    final ok = await shareLocalFile(
      anchor,
      downloaded.video,
      fileName: shareFileName(title, downloaded.video.path),
    );
    if (ok || !anchor.mounted) return;
    ScaffoldMessenger.maybeOf(anchor)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.fileShareFailed)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = this.source;
    if (source == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context)!;
        final progress = ref.watch(videoDownloadsProvider)[source.downloadKey];
        final downloadedList = ref
            .watch(downloadedVideosProvider)
            .asData
            ?.value;
        final downloaded = downloadedList
            ?.where((v) => v.key == source.downloadKey)
            .firstOrNull;
        final isDownloaded = controller.isLocal || downloaded != null;

        if (isDownloaded) {
          final doneIcon = IconButton(
            color: iconColor,
            icon: const Icon(Icons.download_done),
            tooltip: l10n.videoDownloaded,
            onPressed: null,
          );
          if (downloaded == null) return doneIcon;
          final opensWithApp = shareOpensWithDefaultApp();
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (anchor) => IconButton(
                  color: iconColor,
                  icon: Icon(opensWithApp ? Icons.open_in_new : Icons.share),
                  tooltip: opensWithApp
                      ? l10n.fileOpenWithDefaultApp
                      : l10n.fileShare,
                  onPressed: () {
                    onAfterAction?.call();
                    unawaited(_share(anchor, downloaded, l10n));
                  },
                ),
              ),
              doneIcon,
            ],
          );
        }

        if (progress != null) {
          return IconButton(
            color: iconColor,
            tooltip: l10n.videoCancelDownload,
            onPressed: () {
              ref
                  .read(videoDownloadsProvider.notifier)
                  .cancel(source.downloadKey);
              onAfterAction?.call();
            },
            icon: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                value: progress > 0 ? progress : null,
                strokeWidth: 2.5,
                color: iconColor ?? Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }

        if (controller.hasError) return const SizedBox.shrink();

        return IconButton(
          color: iconColor,
          icon: const Icon(Icons.download_outlined),
          tooltip: l10n.videoDownload,
          onPressed: controller.isLoading
              ? null
              : () {
                  onAfterAction?.call();
                  unawaited(_startDownload(context, ref, source, l10n));
                },
        );
      },
    );
  }
}
