import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/files/files_providers.dart';
import 'package:uomoe/features/files/folder_page.dart';
import 'package:uomoe/shared/state_views.dart';

/// Settings sub-page at `/settings/downloads` listing all locally downloaded
/// files from [DownloadStore] sorted by size descending (spec §6.8).
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  bool _deletingAll = false;
  final Set<int> _deletingIds = {};

  Future<void> _confirmDeleteOne(DownloadedFile item) async {
    if (_deletingIds.contains(item.fileId)) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.filesDeleteLocalConfirmTitle),
        content: Text(l10n.filesDeleteLocalConfirmBody(item.displayName)),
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
    if (confirmed != true || !mounted) return;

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

  Future<void> _confirmDeleteAll(List<DownloadedFile> files) async {
    if (_deletingAll || files.isEmpty) return;

    final l10n = AppLocalizations.of(context)!;
    final totalFormatted = formatFileSize(totalDownloadsSize(files));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.downloadsDeleteAllConfirmTitle),
        content: Text(
          l10n.downloadsDeleteAllConfirmBody(files.length, totalFormatted),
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
    final rawFiles = downloadsAsync.asData?.value;
    final hasFiles = rawFiles != null && rawFiles.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeDownloads),
        actions: [
          if (hasFiles)
            TextButton.icon(
              onPressed: _deletingAll
                  ? null
                  : () => unawaited(_confirmDeleteAll(rawFiles)),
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
      body: downloadsAsync.when(
        loading: () => const SkeletonListView(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(downloadedFilesProvider),
        ),
        data: (files) {
          if (files.isEmpty) {
            return EmptyState(
              icon: Icons.download_done,
              message: l10n.downloadsEmpty,
            );
          }

          final sorted = sortDownloadsBySizeDesc(files);
          final totalFormatted = formatFileSize(totalDownloadsSize(sorted));
          final now = DateTime.now();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(downloadedFilesProvider);
              await ref.read(downloadedFilesProvider.future);
            },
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.downloadsTotalSize(
                                            totalFormatted,
                                          ),
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          l10n.downloadsFileCount(
                                            sorted.length,
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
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
                        for (var i = 0; i < sorted.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 56),
                          _DownloadedFileRow(
                            item: sorted[i],
                            now: now,
                            locale: locale,
                            deleting: _deletingIds.contains(sorted[i].fileId),
                            l10n: l10n,
                            theme: theme,
                            colorScheme: colorScheme,
                            onTap: () => unawaited(
                              context.push(
                                '/files/${sorted[i].fileId}',
                                extra: sorted[i],
                              ),
                            ),
                            onDelete: () =>
                                unawaited(_confirmDeleteOne(sorted[i])),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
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
      leading: Icon(
        iconForFileKind(kind),
        color: colorScheme.onSurfaceVariant,
      ),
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

String _formatDownloadedDate(DateTime dt, DateTime now, String locale) {
  final local = dt.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}
