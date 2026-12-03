import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/files/files_providers.dart';
import 'package:uomoe/features/files/folder_page.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/local_file_actions.dart';
import 'package:uomoe/shared/state_views.dart';

enum _PreviewPhase {
  initializing,
  downloading,
  resolvingWebPreview,
  viewingPdf,
  viewingImage,
  openedInWeb,
  unsupported,
  fallbackCanvasWeb,
  error,
}

/// Top-level file preview page registered at `/files/:fileId` (spec §6.7).
///
/// Accepts an optional [canvasFile] (or [downloadedFile]) passed via route
/// `extra`:
/// - `pdf`: downloads if needed (with progress) and displays via `pdfrx`.
/// - `image`: downloads if needed and displays in an `InteractiveViewer`.
/// - `office`: requests `FilesApi.previewUrl(fileId)` → pushes `/web`; falls
///   back to downloading and opening with the system on `null` or error.
/// - `other`: downloads if needed and opens with the system via `url_launcher`.
///
/// When opened without `extra` and no local download exists, fetches the file's
/// metadata via `FilesApi.watchFile(fileId)` and continues with the normal
/// kind-based preview, falling back to the Canvas website only when metadata
/// retrieval fails with a server/unexpected error (e.g. 403/404).
class FilePreviewPage extends ConsumerStatefulWidget {
  const FilePreviewPage({
    super.key,
    required this.fileId,
    this.canvasFile,
    this.downloadedFile,
    this.courseId,
    this.moduleItemId,
  });

  final int fileId;
  final CanvasFile? canvasFile;
  final DownloadedFile? downloadedFile;
  final int? courseId;
  final int? moduleItemId;

  @override
  ConsumerState<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends ConsumerState<FilePreviewPage> {
  _PreviewPhase _phase = _PreviewPhase.initializing;
  CanvasFile? _resolvedFile;
  DownloadedFile? _localFile;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  Object? _error;
  bool _openingExternalAction = false;
  final PdfViewerController _pdfController = PdfViewerController();
  bool _deletingLocal = false;

  Uri get _canvasFallbackUrl =>
      Uri.https(defaultCanvasHost, '/files/${widget.fileId}');

  FileKind get _kind {
    final mime = _resolvedFile?.contentType ?? '';
    final primaryName =
        _resolvedFile?.displayName ?? _localFile?.displayName ?? '';
    final primary = fileKindOf(mime, primaryName);
    if (primary == FileKind.other && _resolvedFile?.filename != null) {
      return fileKindOf(mime, _resolvedFile!.filename!);
    }
    return primary;
  }

  IconData get _shareIcon =>
      shareOpensWithDefaultApp() ? Icons.open_in_new : Icons.share;

  String _shareLabel(AppLocalizations l10n) =>
      shareOpensWithDefaultApp() ? l10n.fileOpenWithDefaultApp : l10n.fileShare;

  String _title(AppLocalizations l10n) {
    final name = _resolvedFile?.displayName ?? _localFile?.displayName ?? '';
    return name.trim().isNotEmpty ? name.trim() : l10n.routeFilePreview;
  }

  @override
  void initState() {
    super.initState();
    _resolvedFile = widget.canvasFile;
    _localFile = widget.downloadedFile;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_startPreviewFlow());
      }
    });
  }

  @override
  void didUpdateWidget(covariant FilePreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fileId != widget.fileId ||
        oldWidget.canvasFile != widget.canvasFile ||
        oldWidget.downloadedFile != widget.downloadedFile) {
      _resolvedFile = widget.canvasFile;
      _localFile = widget.downloadedFile;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_startPreviewFlow());
        }
      });
    }
  }

  Future<void> _startPreviewFlow() async {
    setState(() {
      _phase = _PreviewPhase.initializing;
      _error = null;
      _receivedBytes = 0;
      _totalBytes = 0;
    });

    var existing =
        _localFile ?? await ref.read(downloadStoreProvider).find(widget.fileId);
    if (existing != null && !await existing.file.exists()) {
      existing = null;
    }
    if (!mounted) return;
    if (existing != _localFile) {
      setState(() => _localFile = existing);
    }

    if (_resolvedFile == null && _localFile == null) {
      try {
        final fetched = await ref
            .read(canvasClientProvider)
            .files
            .watchFile(widget.fileId)
            .last;
        if (!mounted) return;
        setState(() => _resolvedFile = fetched);
      } on NeedsLoginException catch (error) {
        if (!mounted) return;
        setState(() {
          _error = error;
          _phase = _PreviewPhase.error;
        });
        return;
      } on OfflineException catch (error) {
        if (!mounted) return;
        setState(() {
          _error = error;
          _phase = _PreviewPhase.error;
        });
        return;
      } catch (_) {
        if (!mounted) return;
        setState(() => _phase = _PreviewPhase.fallbackCanvasWeb);
        await _openOnCanvasFallback();
        return;
      }
    }

    switch (_kind) {
      case FileKind.pdf:
        final local = await _ensureDownloaded();
        if (!mounted || local == null) return;
        setState(() => _phase = _PreviewPhase.viewingPdf);
        return;

      case FileKind.image:
        final local = await _ensureDownloaded();
        if (!mounted || local == null) return;
        setState(() => _phase = _PreviewPhase.viewingImage);
        return;

      case FileKind.office:
        await _openOfficePreview();
        return;

      case FileKind.other:
        final local = await _ensureDownloaded();
        if (!mounted || local == null) return;
        setState(() => _phase = _PreviewPhase.unsupported);
        return;
    }
  }

  Future<DownloadedFile?> _ensureDownloaded() async {
    final canvasFile = _resolvedFile;
    final existing = _localFile;

    if (existing != null) {
      final isFresh =
          canvasFile == null ||
          canvasFile.updatedAt == null ||
          !canvasFile.updatedAt!.isAfter(existing.downloadedAt);
      if (isFresh && await existing.file.exists()) {
        return existing;
      }
    }

    if (canvasFile == null) {
      if (existing != null && await existing.file.exists()) {
        return existing;
      }
      if (mounted) {
        setState(() => _phase = _PreviewPhase.fallbackCanvasWeb);
      }
      return null;
    }

    if (mounted) {
      setState(() {
        _phase = _PreviewPhase.downloading;
        _receivedBytes = 0;
        _totalBytes = canvasFile.size > 0 ? canvasFile.size : 0;
        _error = null;
      });
    }

    try {
      final downloaded = await ref
          .read(filesActionsProvider.notifier)
          .downloadFile(
            canvasFile,
            onProgress: (received, total) {
              if (!mounted) return;
              setState(() {
                _receivedBytes = received;
                if (total > 0) {
                  _totalBytes = total;
                }
              });
            },
          );
      if (!mounted) return null;
      setState(() => _localFile = downloaded);
      return downloaded;
    } catch (error) {
      if (!mounted) return null;
      setState(() {
        _error = error;
        _phase = _PreviewPhase.error;
      });
      return null;
    }
  }

  Future<void> _openOfficePreview() async {
    setState(() {
      _phase = _PreviewPhase.resolvingWebPreview;
      _error = null;
    });

    Uri? previewUri;
    try {
      previewUri = await ref
          .read(canvasClientProvider)
          .files
          .previewUrl(widget.fileId);
    } catch (_) {
      previewUri = null;
    }

    if (!mounted) return;

    if (previewUri != null) {
      setState(() => _phase = _PreviewPhase.openedInWeb);
      unawaited(context.push('/web', extra: previewUri));
      return;
    }

    // Fallback when DocViewer previewUrl is null or fails: download and let
    // the user open or share it from the AppBar.
    final local = await _ensureDownloaded();
    if (!mounted || local == null) return;
    setState(() => _phase = _PreviewPhase.unsupported);
  }

  Future<void> _openOnCanvasFallback() async {
    if (!mounted) return;
    await openLinkTarget(context, ref, CanvasWeb(_canvasFallbackUrl));
  }

  /// Opens the local copy with the default app (desktop) or shows the share
  /// sheet anchored at [anchor] (mobile), downloading it first if needed.
  Future<void> _handleShareAction(BuildContext anchor) async {
    if (_openingExternalAction) return;

    if (_resolvedFile == null && _localFile == null) {
      await _openOnCanvasFallback();
      return;
    }

    setState(() => _openingExternalAction = true);
    try {
      DownloadedFile? local = _localFile;
      if (local == null || !await local.file.exists()) {
        final canvasFile = _resolvedFile;
        if (canvasFile == null) {
          if (mounted) {
            await _openOnCanvasFallback();
          }
          return;
        }
        local = await ref
            .read(filesActionsProvider.notifier)
            .downloadFile(
              canvasFile,
              onProgress: (received, total) {
                if (!mounted) return;
                setState(() {
                  _receivedBytes = received;
                  if (total > 0) _totalBytes = total;
                });
              },
            );
        if (!mounted) return;
        setState(() => _localFile = local);
      }

      if (!mounted || !anchor.mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final ok = await shareLocalFile(
        anchor,
        local.file,
        fileName: shareFileName(_title(l10n), local.file.path),
      );
      if (!ok && mounted) _showSnackBar(l10n.fileShareFailed);
    } catch (error) {
      if (!mounted) return;
      _showSnackBar(_localizedError(AppLocalizations.of(context)!, error));
    } finally {
      if (mounted) {
        setState(() => _openingExternalAction = false);
      }
    }
  }

  Future<void> _revealLocalFile() async {
    final local = _localFile;
    if (local == null) return;
    final l10n = AppLocalizations.of(context)!;
    final ok = await revealInFileManager(local.file);
    if (!ok && mounted) _showSnackBar(l10n.fileShowInFolderFailed);
  }

  Future<void> _confirmDeleteLocalCopy() async {
    if (_deletingLocal) return;
    final local = _localFile;
    if (local == null) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.filesDeleteLocalConfirmTitle),
        content: Text(l10n.filesDeleteLocalConfirmBody(_title(l10n))),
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

    setState(() => _deletingLocal = true);
    try {
      await ref
          .read(filesActionsProvider.notifier)
          .deleteLocalFile(widget.fileId);
      if (!mounted) return;
      setState(() => _localFile = null);
      _showSnackBar(l10n.filesDeletedLocalCopy);

      // Pop after deleting so PdfViewer/Image.file never read a removed path.
      if (Navigator.of(context).canPop()) {
        context.pop();
      }
    } finally {
      if (mounted) {
        setState(() => _deletingLocal = false);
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
    final canOpenWith =
        (_resolvedFile != null || _localFile != null) &&
        !_openingExternalAction &&
        _phase != _PreviewPhase.downloading;
    final hasLocalCopy = _localFile != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_title(l10n), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_openingExternalAction)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_resolvedFile != null || _localFile != null)
            Builder(
              builder: (anchor) => IconButton(
                icon: Icon(_shareIcon),
                tooltip: _shareLabel(l10n),
                onPressed: canOpenWith
                    ? () => unawaited(_handleShareAction(anchor))
                    : null,
              ),
            ),
          if (hasLocalCopy)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.filesDeleteLocalCopy,
              onPressed: _deletingLocal
                  ? null
                  : () => unawaited(_confirmDeleteLocalCopy()),
            ),
        ],
      ),
      body: _buildBodyWithSequence(context, l10n),
    );
  }

  Widget _buildBodyWithSequence(BuildContext context, AppLocalizations l10n) {
    final body = _buildBody(context, l10n);
    final courseId = widget.courseId;
    final moduleItemId = widget.moduleItemId;
    final hasSequence = courseId != null && moduleItemId != null;
    final showReveal =
        canRevealInFileManager() &&
        _localFile != null &&
        switch (_phase) {
          _PreviewPhase.viewingPdf ||
          _PreviewPhase.viewingImage ||
          _PreviewPhase.openedInWeb ||
          _PreviewPhase.unsupported => true,
          _ => false,
        };
    if (!hasSequence && !showReveal) return body;

    return Column(
      children: [
        Expanded(child: body),
        if (showReveal)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: TextButton.icon(
                onPressed: () => unawaited(_revealLocalFile()),
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(l10n.fileShowInFolder),
              ),
            ),
          ),
        if (hasSequence)
          ModuleSequenceBar(
            courseId: courseId,
            moduleItemId: moduleItemId,
            asset: ModuleAsset(type: 'file', contentId: widget.fileId),
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    switch (_phase) {
      case _PreviewPhase.initializing:
      case _PreviewPhase.resolvingWebPreview:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  l10n.filePreviewLoadingPreview,
                  style: theme.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        );

      case _PreviewPhase.downloading:
        final progress = _totalBytes > 0
            ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
            : null;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    iconForFileKind(_kind),
                    size: 48,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.filePreviewDownloading,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: progress),
                  if (_totalBytes > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${formatFileSize(_receivedBytes)} / ${formatFileSize(_totalBytes)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );

      case _PreviewPhase.viewingPdf:
        final local = _localFile;
        if (local == null) {
          return ErrorState(
            error: const ServiceFailureException('Missing local PDF file'),
            onRetry: () => unawaited(_startPreviewFlow()),
          );
        }
        return PdfViewer.file(
          local.file.path,
          controller: _pdfController,
          params: PdfViewerParams(
            backgroundColor: colorScheme.surfaceContainerLowest,
            // Draggable scroll thumb on the right showing the current page.
            viewerOverlayBuilder: (context, size, handleLinkTap) => [
              PdfViewerScrollThumb(
                controller: _pdfController,
                thumbSize: const Size(44, 26),
                thumbBuilder: (context, thumbSize, pageNumber, controller) =>
                    _PdfScrollThumb(pageNumber: pageNumber),
              ),
            ],
            loadingBannerBuilder: (context, bytesDownloaded, totalBytes) =>
                const Center(child: CircularProgressIndicator()),
            errorBannerBuilder: (context, error, stackTrace, documentRef) =>
                EmptyState(
                  icon: Icons.picture_as_pdf_outlined,
                  message: l10n.filePreviewPdfError,
                  action: Builder(
                    builder: (anchor) => FilledButton.tonalIcon(
                      onPressed: () => unawaited(_handleShareAction(anchor)),
                      icon: Icon(_shareIcon),
                      label: Text(_shareLabel(l10n)),
                    ),
                  ),
                ),
          ),
        );

      case _PreviewPhase.viewingImage:
        final local = _localFile;
        if (local == null) {
          return ErrorState(
            error: const ServiceFailureException('Missing local image file'),
            onRetry: () => unawaited(_startPreviewFlow()),
          );
        }
        return Container(
          color: colorScheme.surfaceContainerLowest,
          alignment: Alignment.center,
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 5.0,
            child: Image.file(
              local.file,
              fit: BoxFit.contain,
              errorBuilder: (context, _, _) => EmptyState(
                icon: Icons.broken_image_outlined,
                message: l10n.filePreviewImageError,
                action: Builder(
                  builder: (anchor) => FilledButton.tonalIcon(
                    onPressed: () => unawaited(_handleShareAction(anchor)),
                    icon: Icon(_shareIcon),
                    label: Text(_shareLabel(l10n)),
                  ),
                ),
              ),
            ),
          ),
        );

      case _PreviewPhase.openedInWeb:
        return _PreviewNoteView(
          icon: iconForFileKind(_kind),
          title: l10n.filePreviewOpenedInWebTitle,
          body: l10n.filePreviewOpenedInWebBody,
          primaryAction: FilledButton.icon(
            onPressed: () => unawaited(_openOfficePreview()),
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.filePreviewOpenAgain),
          ),
          secondaryAction: Builder(
            builder: (anchor) => OutlinedButton.icon(
              onPressed: _openingExternalAction
                  ? null
                  : () => unawaited(_handleShareAction(anchor)),
              icon: Icon(_shareIcon),
              label: Text(_shareLabel(l10n)),
            ),
          ),
        );

      case _PreviewPhase.unsupported:
        final size = _localFile?.size ?? _resolvedFile?.size ?? 0;
        return _PreviewNoteView(
          icon: iconForFileKind(_kind),
          title: _title(l10n),
          body: [
            if (size > 0) formatFileSize(size),
            l10n.filePreviewUnsupportedBody,
          ].join('\n'),
        );

      case _PreviewPhase.fallbackCanvasWeb:
        return _PreviewNoteView(
          icon: Icons.open_in_browser,
          title: l10n.routeFilePreview,
          body: l10n.filePreviewMetadataUnavailable,
          primaryAction: FilledButton.icon(
            onPressed: () => unawaited(_openOnCanvasFallback()),
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.filePreviewOpenOnCanvas),
          ),
        );

      case _PreviewPhase.error:
        return ErrorState(
          error: _error ?? Exception('Unknown error'),
          onRetry: () => unawaited(_startPreviewFlow()),
        );
    }
  }
}

/// Right-edge PDF scroll thumb: a pill with the current page number.
class _PdfScrollThumb extends StatelessWidget {
  const _PdfScrollThumb({required this.pageNumber});

  final int? pageNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Material(
        color: colorScheme.surfaceContainerHighest,
        elevation: 2,
        shape: const StadiumBorder(),
        child: Center(
          child: Text(
            pageNumber?.toString() ?? '',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewNoteView extends StatelessWidget {
  const _PreviewNoteView({
    required this.icon,
    required this.title,
    required this.body,
    this.primaryAction,
    this.secondaryAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? primaryAction;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (primaryAction != null) ...[
                const SizedBox(height: 20),
                primaryAction!,
              ],
              if (secondaryAction != null) ...[
                const SizedBox(height: 12),
                secondaryAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _localizedError(AppLocalizations l10n, Object error) {
  return switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
      statusCode,
    ),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorUnknown,
  };
}
