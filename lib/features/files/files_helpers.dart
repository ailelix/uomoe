import 'package:uomoe/core/uomoe_core.dart';

/// One segment in the folder breadcrumb trail (spec §6.7).
class FolderBreadcrumb {
  const FolderBreadcrumb({
    required this.folderId,
    required this.label,
    this.isRoot = false,
  });

  final int folderId;
  final String label;
  final bool isRoot;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderBreadcrumb &&
          other.folderId == folderId &&
          other.label == label &&
          other.isRoot == isRoot);

  @override
  int get hashCode => Object.hash(folderId, label, isRoot);

  @override
  String toString() =>
      'FolderBreadcrumb(folderId: $folderId, label: $label, isRoot: $isRoot)';
}

/// Formats a byte count into a human-readable size string (B, KB, MB, GB).
String formatFileSize(int bytes) {
  final safe = bytes < 0 ? 0 : bytes;
  const kb = 1024;
  const mb = 1024 * 1024;
  const gb = 1024 * 1024 * 1024;

  if (safe < kb) {
    return '$safe B';
  }
  if (safe < mb) {
    return '${(safe / kb).toStringAsFixed(1)} KB';
  }
  if (safe < gb) {
    return '${(safe / mb).toStringAsFixed(1)} MB';
  }
  return '${(safe / gb).toStringAsFixed(1)} GB';
}

/// Builds the breadcrumb path from [rootFolder] down to [currentFolderId]
/// using metadata accumulated in [knownFolders].
///
/// Guards against cyclic `parentFolderId` links and falls back gracefully
/// when a deep-linked folder ID has not been visited via its ancestors.
List<FolderBreadcrumb> buildFolderBreadcrumbs({
  required CanvasFolder rootFolder,
  required int? currentFolderId,
  required Map<int, CanvasFolder> knownFolders,
  required String rootLabel,
  String Function(int folderId)? unknownFolderLabel,
}) {
  final rootCrumb = FolderBreadcrumb(
    folderId: rootFolder.id,
    label: rootLabel,
    isRoot: true,
  );
  if (currentFolderId == null || currentFolderId == rootFolder.id) {
    return [rootCrumb];
  }

  final fallback = unknownFolderLabel ?? (int id) => '#$id';
  final reversedChain = <FolderBreadcrumb>[];
  final visited = <int>{rootFolder.id};
  int? cursor = currentFolderId;

  while (cursor != null && !visited.contains(cursor)) {
    visited.add(cursor);
    final folder = knownFolders[cursor];
    if (folder == null) {
      reversedChain.add(
        FolderBreadcrumb(folderId: cursor, label: fallback(cursor)),
      );
      break;
    }
    reversedChain.add(
      FolderBreadcrumb(
        folderId: folder.id,
        label: _folderDisplayLabel(folder, fallback),
      ),
    );
    cursor = folder.parentFolderId;
  }

  return [rootCrumb, ...reversedChain.reversed];
}

String _folderDisplayLabel(
  CanvasFolder folder,
  String Function(int folderId) fallback,
) {
  final name = folder.name.trim();
  if (name.isNotEmpty) return name;
  final fullName = folder.fullName?.trim();
  if (fullName != null && fullName.isNotEmpty) {
    final segments = fullName.split('/').where((s) => s.trim().isNotEmpty);
    if (segments.isNotEmpty) return segments.last.trim();
  }
  return fallback(folder.id);
}

/// Returns a new list of [DownloadedFile]s sorted by size descending, breaking
/// ties by `downloadedAt` descending, `displayName` case-insensitively
/// ascending, and `fileId` ascending (spec §6.8).
List<DownloadedFile> sortDownloadsBySizeDesc(Iterable<DownloadedFile> files) {
  final list = files.toList(growable: false);
  list.sort((a, b) {
    final bySize = b.size.compareTo(a.size);
    if (bySize != 0) return bySize;
    final byTime = b.downloadedAt.compareTo(a.downloadedAt);
    if (byTime != 0) return byTime;
    final byName = a.displayName.toLowerCase().compareTo(
      b.displayName.toLowerCase(),
    );
    if (byName != 0) return byName;
    return a.fileId.compareTo(b.fileId);
  });
  return list;
}

/// Computes total disk usage in bytes across [files].
int totalDownloadsSize(Iterable<DownloadedFile> files) {
  var total = 0;
  for (final file in files) {
    if (file.size > 0) {
      total += file.size;
    }
  }
  return total;
}

/// Merges a refreshed first page with subsequently loaded paged items, keeping
/// first-page ordering and deduplicating by [idOf].
List<T> mergeUniqueById<T>(
  List<T> firstPage,
  List<T> extraItems,
  int Function(T item) idOf,
) {
  final seen = <int>{};
  final merged = <T>[];
  for (final item in firstPage) {
    if (seen.add(idOf(item))) {
      merged.add(item);
    }
  }
  for (final item in extraItems) {
    if (seen.add(idOf(item))) {
      merged.add(item);
    }
  }
  return merged;
}

/// Returns `true` when [error] is a Canvas 403 rejection (e.g. a course with
/// the Files tab disabled by the instructor).
bool isFilesForbiddenError(Object error) =>
    error is ServerRejectedException && error.statusCode == 403;
