import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';

/// Combined first-page snapshot of subfolders and files inside a Canvas folder
/// (spec §6.7).
@immutable
class FolderContentSnapshot {
  const FolderContentSnapshot({
    required this.subfoldersPage,
    required this.filesPage,
    required this.isRefreshing,
    this.updatedAt,
  });

  final Paged<CanvasFolder> subfoldersPage;
  final Paged<CanvasFile> filesPage;
  final bool isRefreshing;
  final DateTime? updatedAt;
}

Stream<StreamSnapshot<T>> _wrapRefreshStream<T>(
  Stream<T> source, {
  required bool forceNetwork,
  required void Function(void Function()) onDispose,
}) {
  final controller = StreamController<StreamSnapshot<T>>();
  var hasValue = false;
  late T lastValue;
  DateTime? lastUpdatedAt;

  final subscription = source.listen(
    (value) {
      hasValue = true;
      lastValue = value;
      lastUpdatedAt = DateTime.now();
      if (!controller.isClosed) {
        controller.add(
          StreamSnapshot<T>(
            data: value,
            isRefreshing: !forceNetwork,
            updatedAt: lastUpdatedAt,
          ),
        );
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!controller.isClosed) {
        controller.addError(error, stackTrace);
      }
    },
    onDone: () {
      if (!controller.isClosed) {
        if (hasValue && !forceNetwork) {
          controller.add(
            StreamSnapshot<T>(
              data: lastValue,
              isRefreshing: false,
              updatedAt: lastUpdatedAt,
            ),
          );
        }
        controller.close();
      }
    },
  );

  onDispose(() {
    subscription.cancel();
    controller.close();
  });

  return controller.stream;
}

final _rootFolderForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});
final _folderContentForceNetworkProvider = Provider<Set<int>>((ref) => <int>{});

/// Watches the root [CanvasFolder] for [courseId] (spec §6.7).
final courseRootFolderProvider =
    StreamProvider.family<StreamSnapshot<CanvasFolder>, int>((ref, courseId) {
      final filesApi = ref.watch(canvasClientProvider).files;
      final forceNetwork = ref
          .read(_rootFolderForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        filesApi.watchRootFolder(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches the first pages of subfolders and files inside [folderId] together
/// (spec §5.3, §6.7).
final folderContentProvider =
    StreamProvider.family<FolderContentSnapshot, int>((ref, folderId) {
      final filesApi = ref.watch(canvasClientProvider).files;
      final forceNetwork = ref
          .read(_folderContentForceNetworkProvider)
          .remove(folderId);

      final subfoldersStream = filesApi.watchSubfolders(
        folderId,
        forceNetwork: forceNetwork,
      );
      final filesStream = filesApi.watchFiles(
        folderId,
        forceNetwork: forceNetwork,
      );

      final controller = StreamController<FolderContentSnapshot>();
      Paged<CanvasFolder>? lastSubfolders;
      Paged<CanvasFile>? lastFiles;
      DateTime? lastUpdatedAt;
      var subfoldersDone = false;
      var filesDone = false;
      var lastEmittedRefreshing = false;
      var hasEmitted = false;

      void emitIfReady() {
        if (controller.isClosed) return;
        if (lastSubfolders == null && lastFiles == null) return;
        if (lastSubfolders == null && !subfoldersDone) return;
        if (lastFiles == null && !filesDone) return;

        final refreshing = !forceNetwork && (!subfoldersDone || !filesDone);
        lastEmittedRefreshing = refreshing;
        hasEmitted = true;
        controller.add(
          FolderContentSnapshot(
            subfoldersPage:
                lastSubfolders ?? const Paged<CanvasFolder>(items: []),
            filesPage: lastFiles ?? const Paged<CanvasFile>(items: []),
            isRefreshing: refreshing,
            updatedAt: lastUpdatedAt,
          ),
        );
      }

      void closeIfBothDone() {
        if (!subfoldersDone || !filesDone || controller.isClosed) return;
        if ((lastSubfolders != null || lastFiles != null) &&
            (!hasEmitted || lastEmittedRefreshing)) {
          emitIfReady();
        }
        controller.close();
      }

      final subfoldersSub = subfoldersStream.listen(
        (page) {
          lastSubfolders = page;
          lastUpdatedAt = DateTime.now();
          emitIfReady();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!controller.isClosed) {
            controller.addError(error, stackTrace);
          }
          subfoldersDone = true;
          closeIfBothDone();
        },
        onDone: () {
          subfoldersDone = true;
          closeIfBothDone();
        },
      );

      final filesSub = filesStream.listen(
        (page) {
          lastFiles = page;
          lastUpdatedAt = DateTime.now();
          emitIfReady();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!controller.isClosed) {
            controller.addError(error, stackTrace);
          }
          filesDone = true;
          closeIfBothDone();
        },
        onDone: () {
          filesDone = true;
          closeIfBothDone();
        },
      );

      ref.onDispose(() {
        subfoldersSub.cancel();
        filesSub.cancel();
        controller.close();
      });

      return controller.stream;
    });

/// Accumulates seen [CanvasFolder] metadata (name, parentFolderId) across
/// folder navigation so breadcrumbs can display ancestor names without a
/// dedicated `getFolder` API in `core`.
class KnownFoldersNotifier extends Notifier<Map<int, CanvasFolder>> {
  @override
  Map<int, CanvasFolder> build() => const <int, CanvasFolder>{};

  void recordFolders(Iterable<CanvasFolder> folders) {
    Map<int, CanvasFolder>? next;
    for (final folder in folders) {
      final existing = (next ?? state)[folder.id];
      if (existing == null ||
          existing.name != folder.name ||
          existing.parentFolderId != folder.parentFolderId ||
          existing.fullName != folder.fullName) {
        next ??= Map<int, CanvasFolder>.of(state);
        next[folder.id] = folder;
      }
    }
    if (next != null) {
      state = Map<int, CanvasFolder>.unmodifiable(next);
    }
  }
}

final knownFoldersProvider =
    NotifierProvider<KnownFoldersNotifier, Map<int, CanvasFolder>>(
      KnownFoldersNotifier.new,
    );

/// Lists all locally downloaded files from [DownloadStore] (spec §6.7, §6.8).
final downloadedFilesProvider = FutureProvider<List<DownloadedFile>>((ref) {
  return ref.watch(downloadStoreProvider).list();
});

/// Set of Canvas file IDs currently present in [DownloadStore].
final downloadedFileIdsProvider = Provider<Set<int>>((ref) {
  final files = ref.watch(downloadedFilesProvider).asData?.value;
  if (files == null || files.isEmpty) return const <int>{};
  return {for (final f in files) f.fileId};
});

/// Coordinates forced network refreshes, file downloads, and local copy
/// deletions across folder browsing, preview, and the Downloads settings page.
class FilesActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> refreshCourseRoot(int courseId) async {
    ref.read(_rootFolderForceNetworkProvider).add(courseId);
    ref.invalidate(courseRootFolderProvider(courseId));
    ref.invalidate(downloadedFilesProvider);
    try {
      await ref.read(courseRootFolderProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView / 403 handler.
    }
  }

  Future<void> refreshFolder({
    required int courseId,
    required int folderId,
  }) async {
    ref.read(_rootFolderForceNetworkProvider).add(courseId);
    ref.read(_folderContentForceNetworkProvider).add(folderId);

    ref.invalidate(courseRootFolderProvider(courseId));
    ref.invalidate(folderContentProvider(folderId));
    ref.invalidate(downloadedFilesProvider);

    try {
      await ref.read(folderContentProvider(folderId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView / 403 handler.
    }
  }

  Future<DownloadedFile> downloadFile(
    CanvasFile file, {
    void Function(int received, int total)? onProgress,
  }) async {
    final downloaded = await ref
        .read(canvasClientProvider)
        .files
        .download(file, onProgress: onProgress);
    ref.invalidate(downloadedFilesProvider);
    return downloaded;
  }

  Future<void> deleteLocalFile(int fileId) async {
    await ref.read(downloadStoreProvider).delete(fileId);
    ref.invalidate(downloadedFilesProvider);
  }

  Future<void> deleteAllLocalFiles() async {
    await ref.read(downloadStoreProvider).clear();
    ref.invalidate(downloadedFilesProvider);
  }
}

final filesActionsProvider = NotifierProvider<FilesActionsNotifier, void>(
  FilesActionsNotifier.new,
);
