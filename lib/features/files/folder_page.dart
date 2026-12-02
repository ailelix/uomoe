import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/files/files_providers.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Material icon representing a [FileKind].
IconData iconForFileKind(FileKind kind) => switch (kind) {
  FileKind.pdf => Icons.picture_as_pdf_outlined,
  FileKind.image => Icons.image_outlined,
  FileKind.office => Icons.description_outlined,
  FileKind.other => Icons.insert_drive_file_outlined,
};

/// Course Files browser at `/courses/:cid/files` with optional `?folder=<id>`
/// query parameter (spec §6.7).
///
/// Renders breadcrumb navigation at the top, subfolders followed by paged
/// files, downloaded status indicators (`download_done` / `cloud_outlined`),
/// long-press local copy deletion, pull-to-refresh (`forceNetwork: true`),
/// and a friendly unavailable state when Canvas responds with 403.
class FolderPage extends ConsumerStatefulWidget {
  const FolderPage({super.key, required this.courseId, this.folderId});

  final int courseId;

  /// Target subfolder ID, or `null` to show the course's root folder.
  final int? folderId;

  @override
  ConsumerState<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends ConsumerState<FolderPage> {
  final List<CanvasFolder> _extraSubfolders = [];
  PageCursor? _extraSubfoldersNext;
  bool _hasLoadedExtraSubfolders = false;
  bool _loadingMoreSubfolders = false;
  Object? _loadMoreSubfoldersError;
  StreamSubscription<Paged<CanvasFolder>>? _subfoldersSub;

  final List<CanvasFile> _extraFiles = [];
  PageCursor? _extraFilesNext;
  bool _hasLoadedExtraFiles = false;
  bool _loadingMoreFiles = false;
  Object? _loadMoreFilesError;
  StreamSubscription<Paged<CanvasFile>>? _filesSub;

  int _paginationGeneration = 0;

  @override
  void didUpdateWidget(covariant FolderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId ||
        oldWidget.folderId != widget.folderId) {
      _resetPagination();
    }
  }

  @override
  void dispose() {
    _subfoldersSub?.cancel();
    _filesSub?.cancel();
    super.dispose();
  }

  void _resetPagination() {
    _subfoldersSub?.cancel();
    _subfoldersSub = null;
    _filesSub?.cancel();
    _filesSub = null;
    _paginationGeneration++;

    _extraSubfolders.clear();
    _extraSubfoldersNext = null;
    _hasLoadedExtraSubfolders = false;
    _loadingMoreSubfolders = false;
    _loadMoreSubfoldersError = null;

    _extraFiles.clear();
    _extraFilesNext = null;
    _hasLoadedExtraFiles = false;
    _loadingMoreFiles = false;
    _loadMoreFilesError = null;
  }

  Future<void> _handleSignInAgain(int? activeFolderId) async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await _handleRefresh(activeFolderId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _handleRefresh(int? activeFolderId) async {
    setState(_resetPagination);
    final actions = ref.read(filesActionsProvider.notifier);
    if (activeFolderId == null) {
      await actions.refreshCourseRoot(widget.courseId);
    } else {
      await actions.refreshFolder(
        courseId: widget.courseId,
        folderId: activeFolderId,
      );
    }
  }

  void _loadMoreSubfolders(PageCursor cursor) {
    if (_loadingMoreSubfolders) return;
    _subfoldersSub?.cancel();

    final generation = _paginationGeneration;
    final baseCount = _extraSubfolders.length;

    setState(() {
      _loadingMoreSubfolders = true;
      _loadMoreSubfoldersError = null;
    });

    final stream = ref
        .read(canvasClientProvider)
        .files
        .watchNextSubfolders(cursor);

    _subfoldersSub = stream.listen(
      (page) {
        if (!mounted || generation != _paginationGeneration) return;
        ref.read(knownFoldersProvider.notifier).recordFolders(page.items);
        setState(() {
          _extraSubfolders
            ..length = baseCount
            ..addAll(page.items);
          _extraSubfoldersNext = page.next;
          _hasLoadedExtraSubfolders = true;
          _loadMoreSubfoldersError = null;
        });
      },
      onError: (Object error, StackTrace _) {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMoreSubfolders = false;
          _loadMoreSubfoldersError = error;
        });
      },
      onDone: () {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMoreSubfolders = false;
        });
      },
    );
  }

  void _loadMoreFiles(PageCursor cursor) {
    if (_loadingMoreFiles) return;
    _filesSub?.cancel();

    final generation = _paginationGeneration;
    final baseCount = _extraFiles.length;

    setState(() {
      _loadingMoreFiles = true;
      _loadMoreFilesError = null;
    });

    final stream = ref.read(canvasClientProvider).files.watchNextFiles(cursor);

    _filesSub = stream.listen(
      (page) {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _extraFiles
            ..length = baseCount
            ..addAll(page.items);
          _extraFilesNext = page.next;
          _hasLoadedExtraFiles = true;
          _loadMoreFilesError = null;
        });
      },
      onError: (Object error, StackTrace _) {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMoreFiles = false;
          _loadMoreFilesError = error;
        });
      },
      onDone: () {
        if (!mounted || generation != _paginationGeneration) return;
        setState(() {
          _loadingMoreFiles = false;
        });
      },
    );
  }

  void _openFolder(CanvasFolder folder, {required bool isTwoPane}) {
    ref.read(knownFoldersProvider.notifier).recordFolders([folder]);
    final location = '/courses/${widget.courseId}/files?folder=${folder.id}';
    if (isTwoPane) {
      context.go(location);
    } else {
      unawaited(context.push(location));
    }
  }

  void _navigateToBreadcrumb(FolderBreadcrumb crumb) {
    final location = crumb.isRoot
        ? '/courses/${widget.courseId}/files'
        : '/courses/${widget.courseId}/files?folder=${crumb.folderId}';
    context.go(location);
  }

  void _openFile(CanvasFile file) {
    unawaited(context.push('/files/${file.id}', extra: file));
  }

  Future<void> _confirmDeleteLocalCopy(CanvasFile file) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.filesDeleteLocalConfirmTitle),
        content: Text(l10n.filesDeleteLocalConfirmBody(file.displayName)),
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

    await ref.read(filesActionsProvider.notifier).deleteLocalFile(file.id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.filesDeletedLocalCopy)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final rootAsync = ref.watch(courseRootFolderProvider(widget.courseId));
    final knownFolders = ref.watch(knownFoldersProvider);
    final downloadedIds = ref.watch(downloadedFileIdsProvider);
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    ref.listen<AsyncValue<StreamSnapshot<CanvasFolder>>>(
      courseRootFolderProvider(widget.courseId),
      (_, next) {
        final root = next.asData?.value.data;
        if (root != null) {
          ref.read(knownFoldersProvider.notifier).recordFolders([root]);
        }
      },
    );

    final rootFolder = rootAsync.asData?.value.data;
    if (rootFolder != null && !knownFolders.containsKey(rootFolder.id)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(knownFoldersProvider.notifier).recordFolders([rootFolder]);
        }
      });
    }

    final activeFolderId = widget.folderId ?? rootFolder?.id;
    final currentKnownFolder = activeFolderId != null
        ? knownFolders[activeFolderId]
        : null;
    final isAtRoot =
        widget.folderId == null ||
        (rootFolder != null && widget.folderId == rootFolder.id);
    final appBarTitle =
        !isAtRoot &&
            currentKnownFolder != null &&
            currentKnownFolder.name.trim().isNotEmpty
        ? currentKnownFolder.name.trim()
        : l10n.routeFiles;

    final hideLeading = isTwoPane && isAtRoot;

    // 403 on root folder means the course has Files disabled.
    if (rootAsync.hasError &&
        !rootAsync.hasValue &&
        isFilesForbiddenError(rootAsync.error!)) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !hideLeading,
          title: Text(l10n.routeFiles),
        ),
        body: EmptyState(
          icon: Icons.folder_off_outlined,
          message: l10n.filesUnavailableForCourse,
        ),
      );
    }

    if (activeFolderId == null) {
      final rootSnapshot = rootAsync.hasValue ? rootAsync.requireValue : null;
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !hideLeading,
          title: Text(l10n.routeFiles),
          actions: [RefreshButton(onRefresh: () => _handleRefresh(null))],
        ),
        body: AsyncValueView<StreamSnapshot<CanvasFolder>>(
          value: rootAsync,
          isRefreshing: rootSnapshot?.isRefreshing ?? false,
          cachedAt: rootSnapshot?.updatedAt,
          onRetry: () => _handleRefresh(null),
          onSignIn: shellShowsLoginBanner
              ? null
              : () => unawaited(_handleSignInAgain(null)),
          data: (_) => const SkeletonListView(),
        ),
      );
    }

    ref.listen<AsyncValue<FolderContentSnapshot>>(
      folderContentProvider(activeFolderId),
      (_, next) {
        final items = next.asData?.value.subfoldersPage.items;
        if (items != null && items.isNotEmpty) {
          ref.read(knownFoldersProvider.notifier).recordFolders(items);
        }
      },
    );

    final contentAsync = ref.watch(folderContentProvider(activeFolderId));

    final initialSubfolders = contentAsync.asData?.value.subfoldersPage.items;
    if (initialSubfolders != null &&
        initialSubfolders.any((f) => !knownFolders.containsKey(f.id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(knownFoldersProvider.notifier)
              .recordFolders(initialSubfolders);
        }
      });
    }

    final breadcrumbs = rootFolder != null
        ? buildFolderBreadcrumbs(
            rootFolder: rootFolder,
            currentFolderId: activeFolderId,
            knownFolders: knownFolders,
            rootLabel: l10n.routeFiles,
            unknownFolderLabel: l10n.filesFolderFallbackName,
          )
        : <FolderBreadcrumb>[];

    // 403 on subfolder/files fetch also renders the friendly unavailable state.
    if (contentAsync.hasError &&
        !contentAsync.hasValue &&
        isFilesForbiddenError(contentAsync.error!)) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !hideLeading,
          title: Text(
            appBarTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: Column(
          children: [
            if (breadcrumbs.isNotEmpty)
              _BreadcrumbBar(
                breadcrumbs: breadcrumbs,
                onTap: _navigateToBreadcrumb,
              ),
            Expanded(
              child: EmptyState(
                icon: Icons.folder_off_outlined,
                message: l10n.filesUnavailableForCourse,
              ),
            ),
          ],
        ),
      );
    }

    final contentValue = contentAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !hideLeading,
        title: Text(appBarTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          RefreshButton(onRefresh: () => _handleRefresh(activeFolderId)),
        ],
      ),
      body: Column(
        children: [
          if (breadcrumbs.isNotEmpty)
            _BreadcrumbBar(
              breadcrumbs: breadcrumbs,
              onTap: _navigateToBreadcrumb,
            ),
          Expanded(
            child: AsyncValueView<FolderContentSnapshot>(
              value: contentAsync,
              isRefreshing: contentValue?.isRefreshing ?? false,
              cachedAt: contentValue?.updatedAt,
              onRetry: () => _handleRefresh(activeFolderId),
              onSignIn: shellShowsLoginBanner
                  ? null
                  : () => unawaited(_handleSignInAgain(activeFolderId)),
              data: (content) {
                final subfolders = mergeUniqueById<CanvasFolder>(
                  content.subfoldersPage.items,
                  _extraSubfolders,
                  (f) => f.id,
                );
                final subfoldersNext = _hasLoadedExtraSubfolders
                    ? _extraSubfoldersNext
                    : content.subfoldersPage.next;

                final files = mergeUniqueById<CanvasFile>(
                  content.filesPage.items,
                  _extraFiles,
                  (f) => f.id,
                );
                final filesNext = _hasLoadedExtraFiles
                    ? _extraFilesNext
                    : content.filesPage.next;

                final isEmpty =
                    subfolders.isEmpty &&
                    files.isEmpty &&
                    subfoldersNext == null &&
                    filesNext == null;

                return PlatformRefresh(
                  onRefresh: () => _handleRefresh(activeFolderId),
                  child: isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: EmptyState(
                                    icon: Icons.folder_open_outlined,
                                    message: l10n.filesFolderEmpty,
                                  ),
                                ),
                              ),
                        )
                      : _FolderItemsList(
                          subfolders: subfolders,
                          subfoldersNext: subfoldersNext,
                          loadingMoreSubfolders: _loadingMoreSubfolders,
                          loadMoreSubfoldersError: _loadMoreSubfoldersError,
                          onLoadMoreSubfolders: subfoldersNext == null
                              ? null
                              : () => _loadMoreSubfolders(subfoldersNext),
                          files: files,
                          filesNext: filesNext,
                          loadingMoreFiles: _loadingMoreFiles,
                          loadMoreFilesError: _loadMoreFilesError,
                          onLoadMoreFiles: filesNext == null
                              ? null
                              : () => _loadMoreFiles(filesNext),
                          downloadedIds: downloadedIds,
                          onTapFolder: (folder) =>
                              _openFolder(folder, isTwoPane: isTwoPane),
                          onTapFile: _openFile,
                          onLongPressDownloadedFile: (file) =>
                              unawaited(_confirmDeleteLocalCopy(file)),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BreadcrumbBar extends StatelessWidget {
  const _BreadcrumbBar({required this.breadcrumbs, required this.onTap});

  final List<FolderBreadcrumb> breadcrumbs;
  final ValueChanged<FolderBreadcrumb> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              for (var i = 0; i < breadcrumbs.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                _BreadcrumbChip(
                  crumb: breadcrumbs[i],
                  isCurrent: i == breadcrumbs.length - 1,
                  onTap: i == breadcrumbs.length - 1
                      ? null
                      : () => onTap(breadcrumbs[i]),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _BreadcrumbChip extends StatelessWidget {
  const _BreadcrumbChip({
    required this.crumb,
    required this.isCurrent,
    required this.onTap,
  });

  final FolderBreadcrumb crumb;
  final bool isCurrent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      color: isCurrent ? colorScheme.onSurface : colorScheme.primary,
      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
    );

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (crumb.isRoot) ...[
            Icon(
              Icons.folder_outlined,
              size: 16,
              color: isCurrent ? colorScheme.onSurface : colorScheme.primary,
            ),
            const SizedBox(width: 4),
          ],
          Text(crumb.label, style: labelStyle),
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: content,
    );
  }
}

class _FolderItemsList extends StatelessWidget {
  const _FolderItemsList({
    required this.subfolders,
    required this.subfoldersNext,
    required this.loadingMoreSubfolders,
    required this.loadMoreSubfoldersError,
    required this.onLoadMoreSubfolders,
    required this.files,
    required this.filesNext,
    required this.loadingMoreFiles,
    required this.loadMoreFilesError,
    required this.onLoadMoreFiles,
    required this.downloadedIds,
    required this.onTapFolder,
    required this.onTapFile,
    required this.onLongPressDownloadedFile,
  });

  final List<CanvasFolder> subfolders;
  final PageCursor? subfoldersNext;
  final bool loadingMoreSubfolders;
  final Object? loadMoreSubfoldersError;
  final VoidCallback? onLoadMoreSubfolders;

  final List<CanvasFile> files;
  final PageCursor? filesNext;
  final bool loadingMoreFiles;
  final Object? loadMoreFilesError;
  final VoidCallback? onLoadMoreFiles;

  final Set<int> downloadedIds;
  final ValueChanged<CanvasFolder> onTapFolder;
  final ValueChanged<CanvasFile> onTapFile;
  final ValueChanged<CanvasFile> onLongPressDownloadedFile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();

    final hasSubfoldersFooter = subfoldersNext != null;
    final hasFilesFooter = filesNext != null;

    final rows = <Widget>[
      for (final folder in subfolders)
        _FolderRow(
          folder: folder,
          l10n: l10n,
          theme: theme,
          colorScheme: colorScheme,
          onTap: () => onTapFolder(folder),
        ),
      if (hasSubfoldersFooter)
        _LoadMoreFooter(
          loading: loadingMoreSubfolders,
          error: loadMoreSubfoldersError,
          onLoadMore: onLoadMoreSubfolders!,
        ),
      for (final file in files)
        _FileRow(
          file: file,
          isDownloaded: downloadedIds.contains(file.id),
          now: now,
          locale: locale,
          l10n: l10n,
          theme: theme,
          colorScheme: colorScheme,
          onTap: () => onTapFile(file),
          onLongPress: downloadedIds.contains(file.id)
              ? () => onLongPressDownloadedFile(file)
              : null,
        ),
      if (hasFilesFooter)
        _LoadMoreFooter(
          loading: loadingMoreFiles,
          error: loadMoreFilesError,
          onLoadMore: onLoadMoreFiles!,
        ),
    ];

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (filesNext != null &&
            !loadingMoreFiles &&
            loadMoreFilesError == null &&
            notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 200) {
          onLoadMoreFiles?.call();
        }
        return false;
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: rows.length,
        separatorBuilder: (_, index) {
          final current = rows[index];
          final next = rows[index + 1];
          if (current is _LoadMoreFooter || next is _LoadMoreFooter) {
            return const SizedBox.shrink();
          }
          return const Divider(height: 1, indent: 56);
        },
        itemBuilder: (_, index) => rows[index],
      ),
    );
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({
    required this.folder,
    required this.l10n,
    required this.theme,
    required this.colorScheme,
    required this.onTap,
  });

  final CanvasFolder folder;
  final AppLocalizations l10n;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (folder.foldersCount > 0)
        l10n.filesFolderSubfoldersCount(folder.foldersCount),
      if (folder.filesCount > 0) l10n.filesFolderFilesCount(folder.filesCount),
    ];

    final name = folder.name.trim().isNotEmpty
        ? folder.name.trim()
        : l10n.filesFolderFallbackName(folder.id);

    return ListTile(
      leading: Icon(Icons.folder_outlined, color: colorScheme.primary),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: parts.isNotEmpty
          ? Text(
              parts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.isDownloaded,
    required this.now,
    required this.locale,
    required this.l10n,
    required this.theme,
    required this.colorScheme,
    required this.onTap,
    required this.onLongPress,
  });

  final CanvasFile file;
  final bool isDownloaded;
  final DateTime now;
  final String locale;
  final AppLocalizations l10n;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final primaryKind = fileKindOf(file.contentType ?? '', file.displayName);
    final kind = primaryKind == FileKind.other && file.filename != null
        ? fileKindOf(file.contentType ?? '', file.filename!)
        : primaryKind;
    final metaParts = <String>[
      formatFileSize(file.size),
      if (file.updatedAt != null) _formatFileDate(file.updatedAt!, now, locale),
    ];

    return ListTile(
      leading: Icon(iconForFileKind(kind), color: colorScheme.onSurfaceVariant),
      title: Text(
        file.displayName,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        metaParts.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Tooltip(
        message: isDownloaded
            ? l10n.filesDownloadedTooltip
            : l10n.filesNotDownloadedTooltip,
        child: Icon(
          isDownloaded ? Icons.download_done : Icons.cloud_outlined,
          size: 20,
          color: isDownloaded
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({
    required this.loading,
    required this.error,
    required this.onLoadMore,
  });

  final bool loading;
  final Object? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _localizedFilesError(l10n, error!),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onLoadMore,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: OutlinedButton(
          onPressed: onLoadMore,
          child: Text(l10n.filesLoadMore),
        ),
      ),
    );
  }
}

String _formatFileDate(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).format(local);
  }
  return DateFormat.yMMMd(locale).format(local);
}

String _localizedFilesError(AppLocalizations l10n, Object error) {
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
