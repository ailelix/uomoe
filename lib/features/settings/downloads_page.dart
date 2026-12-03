import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/files/files_providers.dart';
import 'package:uomoe/features/files/folder_page.dart';
import 'package:uomoe/features/video/video_downloads.dart';
import 'package:uomoe/features/video/video_labels.dart';
import 'package:uomoe/features/video/video_routes.dart';
import 'package:uomoe/features/video/video_source.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Settings sub-page at `/settings/downloads` listing all locally downloaded
/// files from [DownloadStore] and videos from [VideoDownloadStore] (spec §6.8).
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  bool _deletingAll = false;
  final Set<int> _deletingIds = {};
  final Set<String> _deletingVideoKeys = {};

  Future<void> _refreshDownloads() async {
    ref.invalidate(downloadedFilesProvider);
    ref.invalidate(downloadedVideosProvider);
    await Future.wait([
      ref.read(downloadedFilesProvider.future),
      ref.read(downloadedVideosProvider.future),
    ]);
  }

  Future<void> _confirmDeleteOne(DownloadedFile item) async {
    if (_deletingIds.contains(item.fileId)) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmDeleteItem(item.displayName, l10n);
    if (!confirmed || !mounted) return;

    setState(() => _deletingIds.add(item.fileId));
    try {
      await ref
          .read(filesActionsProvider.notifier)
          .deleteLocalFile(item.fileId);
      if (!mounted) return;
      _showSnackBar(l10n.filesDeletedLocalCopy);
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(item.fileId));
      }
    }
  }

  Future<void> _confirmDeleteVideo(
    DownloadedVideo video,
    String displayTitle,
  ) async {
    if (_deletingVideoKeys.contains(video.key)) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmDeleteItem(displayTitle, l10n);
    if (!confirmed || !mounted) return;

    setState(() => _deletingVideoKeys.add(video.key));
    try {
      await ref.read(videoDownloadStoreProvider).delete(video.key);
      ref.invalidate(downloadedVideosProvider);
      if (!mounted) return;
      _showSnackBar(l10n.filesDeletedLocalCopy);
    } finally {
      if (mounted) {
        setState(() => _deletingVideoKeys.remove(video.key));
      }
    }
  }

  Future<bool> _confirmDeleteItem(String name, AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.filesDeleteLocalConfirmTitle),
        content: Text(l10n.filesDeleteLocalConfirmBody(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.filesDeleteAction),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _confirmDeleteAll(
    List<DownloadedFile> files,
    List<DownloadedVideo> videos,
  ) async {
    if (_deletingAll || (files.isEmpty && videos.isEmpty)) return;

    final l10n = AppLocalizations.of(context)!;
    final totalBytes = totalDownloadsSize(files) + _totalVideosSize(videos);
    final totalCount = files.length + videos.length;
    final totalFormatted = formatFileSize(totalBytes);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.downloadsDeleteAllConfirmTitle),
        content: Text(
          l10n.downloadsDeleteAllConfirmBody(totalCount, totalFormatted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.downloadsDeleteAll),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingAll = true);
    try {
      await ref.read(filesActionsProvider.notifier).deleteAllLocalFiles();
      await ref.read(videoDownloadStoreProvider).clear();
      ref.invalidate(downloadedVideosProvider);
      if (!mounted) return;
      _showSnackBar(l10n.downloadsDeletedAll);
    } finally {
      if (mounted) {
        setState(() => _deletingAll = false);
      }
    }
  }

  void _showSnackBar(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final downloadsAsync = ref.watch(downloadedFilesProvider);
    final videosAsync = ref.watch(downloadedVideosProvider);

    final rawFiles = downloadsAsync.asData?.value;
    final rawVideos = videosAsync.asData?.value;
    final validVideos = [
      if (rawVideos != null)
        for (final v in rawVideos)
          if (sourceForDownloadKey(v.key) case final source?) (v, source),
    ];

    final hasAnything =
        (rawFiles != null && rawFiles.isNotEmpty) || validVideos.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeDownloads),
        actions: [
          RefreshButton(onRefresh: _refreshDownloads),
          if (hasAnything)
            TextButton.icon(
              onPressed: _deletingAll
                  ? null
                  : () => unawaited(
                      _confirmDeleteAll(rawFiles ?? const [], [
                        for (final pair in validVideos) pair.$1,
                      ]),
                    ),
              icon: _deletingAll
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_sweep_outlined, size: 18),
              label: Text(l10n.downloadsDeleteAll),
            ),
        ],
      ),
      body: _buildBody(
        l10n: l10n,
        theme: theme,
        colorScheme: colorScheme,
        locale: locale,
        downloadsAsync: downloadsAsync,
        videosAsync: videosAsync,
        validVideos: validVideos,
      ),
    );
  }

  Widget _buildBody({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required String locale,
    required AsyncValue<List<DownloadedFile>> downloadsAsync,
    required AsyncValue<List<DownloadedVideo>> videosAsync,
    required List<(DownloadedVideo, VideoSource)> validVideos,
  }) {
    if (downloadsAsync.isLoading &&
        !downloadsAsync.hasValue &&
        videosAsync.isLoading &&
        !videosAsync.hasValue) {
      return const SkeletonListView();
    }

    if (downloadsAsync.hasError && !downloadsAsync.hasValue) {
      return ErrorState(
        error: downloadsAsync.error!,
        onRetry: () {
          ref.invalidate(downloadedFilesProvider);
          ref.invalidate(downloadedVideosProvider);
        },
      );
    }

    final files = downloadsAsync.asData?.value ?? const <DownloadedFile>[];
    if (files.isEmpty && validVideos.isEmpty) {
      if (videosAsync.hasError) {
        return ErrorState(
          error: videosAsync.error!,
          onRetry: () {
            ref.invalidate(downloadedFilesProvider);
            ref.invalidate(downloadedVideosProvider);
          },
        );
      }
      if (downloadsAsync.isLoading || videosAsync.isLoading) {
        return const SkeletonListView();
      }
      return EmptyState(
        icon: Icons.download_done,
        message: l10n.downloadsEmpty,
      );
    }

    final sortedFiles = sortDownloadsBySizeDesc(files);
    final totalBytes =
        totalDownloadsSize(sortedFiles) +
        _totalVideosSize([for (final pair in validVideos) pair.$1]);
    final totalFormatted = formatFileSize(totalBytes);
    final totalCount = sortedFiles.length + validVideos.length;
    final now = DateTime.now();

    return PlatformRefresh(
      onRefresh: _refreshDownloads,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Card.filled(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.storage_outlined,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.downloadsTotalSize(totalFormatted),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.downloadsFileCount(totalCount),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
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
                  for (var i = 0; i < sortedFiles.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 56),
                    _DownloadedFileRow(
                      item: sortedFiles[i],
                      now: now,
                      locale: locale,
                      deleting: _deletingIds.contains(sortedFiles[i].fileId),
                      l10n: l10n,
                      theme: theme,
                      colorScheme: colorScheme,
                      onTap: () => unawaited(
                        context.push(
                          '/files/${sortedFiles[i].fileId}',
                          extra: sortedFiles[i],
                        ),
                      ),
                      onDelete: () =>
                          unawaited(_confirmDeleteOne(sortedFiles[i])),
                    ),
                  ],
                  if (validVideos.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        l10n.downloadsVideos,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    for (var i = 0; i < validVideos.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 56),
                      _DownloadedVideoRow(
                        video: validVideos[i].$1,
                        source: validVideos[i].$2,
                        now: now,
                        locale: locale,
                        deleting: _deletingVideoKeys.contains(
                          validVideos[i].$1.key,
                        ),
                        l10n: l10n,
                        theme: theme,
                        colorScheme: colorScheme,
                        onTap: () => unawaited(
                          context.push(
                            videoLocation(
                              validVideos[i].$2,
                              branchRoot: videoBranchRootOf(context),
                            ),
                          ),
                        ),
                        onDelete: (displayTitle) => unawaited(
                          _confirmDeleteVideo(validVideos[i].$1, displayTitle),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

int _totalVideosSize(Iterable<DownloadedVideo> videos) {
  var total = 0;
  for (final video in videos) {
    if (video.size > 0) {
      total += video.size;
    }
  }
  return total;
}

class _DownloadedFileRow extends StatelessWidget {
  const _DownloadedFileRow({
    required this.item,
    required this.now,
    required this.locale,
    required this.deleting,
    required this.l10n,
    required this.theme,
    required this.colorScheme,
    required this.onTap,
    required this.onDelete,
  });

  final DownloadedFile item;
  final DateTime now;
  final String locale;
  final bool deleting;
  final AppLocalizations l10n;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf('', item.displayName);
    final subtitle =
        '${formatFileSize(item.size)} · ${_formatDownloadedDate(item.downloadedAt, now, locale)}';

    return ListTile(
      leading: Icon(iconForFileKind(kind), color: colorScheme.onSurfaceVariant),
      title: Text(
        item.displayName,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: deleting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.filesDeleteLocalCopy,
              onPressed: onDelete,
            ),
      onTap: onTap,
    );
  }
}

class _DownloadedVideoRow extends StatelessWidget {
  const _DownloadedVideoRow({
    required this.video,
    required this.source,
    required this.now,
    required this.locale,
    required this.deleting,
    required this.l10n,
    required this.theme,
    required this.colorScheme,
    required this.onTap,
    required this.onDelete,
  });

  final DownloadedVideo video;
  final VideoSource source;
  final DateTime now;
  final String locale;
  final bool deleting;
  final AppLocalizations l10n;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final VoidCallback onTap;
  final void Function(String displayTitle) onDelete;

  @override
  Widget build(BuildContext context) {
    final displayTitle = video.title.isNotEmpty
        ? video.title
        : videoKindLabel(l10n, source);
    final subtitle =
        '${formatFileSize(video.size)} · ${_formatDownloadedDate(video.downloadedAt, now, locale)}';

    return ListTile(
      leading: Icon(
        Icons.play_circle_outline,
        color: colorScheme.onSurfaceVariant,
      ),
      title: Text(displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: deleting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.filesDeleteLocalCopy,
              onPressed: () => onDelete(displayTitle),
            ),
      onTap: onTap,
    );
  }
}

String _formatDownloadedDate(DateTime dt, DateTime now, String locale) {
  final local = dt.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}
