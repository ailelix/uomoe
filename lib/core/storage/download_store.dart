import 'dart:io';

/// Metadata for a downloaded Canvas course file stored on device.
class DownloadedFile {
  const DownloadedFile({
    required this.fileId,
    required this.displayName,
    required this.file,
    required this.size,
    required this.downloadedAt,
  });

  final int fileId;
  final String displayName;
  final File file;
  final int size;
  final DateTime downloadedAt;
}

/// Manages downloaded Canvas files inside the app support directory.
class DownloadStore {
  DownloadStore(this._dir);

  final Directory _dir;

  Directory _itemDir(int fileId) =>
      Directory('${_dir.path}${Platform.pathSeparator}$fileId');

  String _sanitizeName(String raw) {
    final lastSegment = raw.split(RegExp(r'[/\\]')).last.trim();
    final cleaned = lastSegment
        .replaceAll(RegExp(r'\.\.+'), '_')
        .replaceAll(RegExp(r'[\x00-\x1f]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'file';
    }
    return cleaned;
  }

  Future<DownloadedFile?> find(int fileId) async {
    final dir = _itemDir(fileId);
    if (!await dir.exists()) return null;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.lastWhere(
        (s) => s.isNotEmpty,
        orElse: () => '',
      );
      if (name.isEmpty || name.endsWith('.part')) continue;
      final stat = await entity.stat();
      return DownloadedFile(
        fileId: fileId,
        displayName: name,
        file: entity,
        size: stat.size,
        downloadedAt: stat.modified,
      );
    }
    return null;
  }

  Future<DownloadedFile> save(
    int fileId,
    String displayName,
    Future<void> Function(File target) writer,
  ) async {
    final dir = _itemDir(fileId);
    await dir.create(recursive: true);

    final safeName = _sanitizeName(displayName);
    final targetPath = '${dir.path}${Platform.pathSeparator}$safeName';
    final partFile = File('$targetPath.part');
    if (await partFile.exists()) {
      await partFile.delete();
    }

    try {
      await writer(partFile);
      if (!await partFile.exists()) {
        throw StateError('Download writer did not create target file');
      }
      await for (final entity in dir.list()) {
        if (entity is File && entity.path != partFile.path) {
          await entity.delete();
        }
      }
      final committed = await partFile.rename(targetPath);
      final stat = await committed.stat();
      return DownloadedFile(
        fileId: fileId,
        displayName: safeName,
        file: committed,
        size: stat.size,
        downloadedAt: stat.modified,
      );
    } catch (_) {
      if (await partFile.exists()) {
        await partFile.delete();
      }
      rethrow;
    }
  }

  Future<List<DownloadedFile>> list() async {
    if (!await _dir.exists()) return const [];
    final results = <DownloadedFile>[];
    await for (final entity in _dir.list()) {
      if (entity is! Directory) continue;
      final folderName = entity.uri.pathSegments.lastWhere(
        (s) => s.isNotEmpty,
        orElse: () => '',
      );
      final fileId = int.tryParse(folderName);
      if (fileId == null) continue;
      final found = await find(fileId);
      if (found != null) results.add(found);
    }
    results.sort((a, b) => a.fileId.compareTo(b.fileId));
    return results;
  }

  Future<void> delete(int fileId) async {
    final dir = _itemDir(fileId);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<void> clear() async {
    if (await _dir.exists()) {
      await _dir.delete(recursive: true);
    }
  }
}
