import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Disk cache for Canvas and third-party images rendered in HTML content.
///
/// Entries live under a per-account directory so protected Canvas images can
/// never be served to a different signed-in student. The cache is cleared as
/// part of `CoreStorage.clearService(Service.canvas)` on sign-out.
class ImageCacheStore {
  ImageCacheStore(
    this._dir, {
    this.maxBytes = 512 << 20,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Directory _dir;
  final int maxBytes;
  final DateTime Function() _clock;

  /// Bumped by [clear] so a download that started before sign-out cannot
  /// repopulate the cache afterwards with the previous account's image.
  int _generation = 0;
  int get generation => _generation;

  static final _safeAccount = RegExp(r'[^A-Za-z0-9._-]');

  File fileFor(String account, String url) {
    final hash = sha256.convert(utf8.encode('$account|$url')).toString();
    final folder = account.replaceAll(_safeAccount, '_');
    return File(
      '${_dir.path}${Platform.pathSeparator}$folder'
      '${Platform.pathSeparator}$hash',
    );
  }

  /// Returns the cached bytes for [url] under [account], if present.
  Future<File?> find(String account, String url) async {
    final file = fileFor(account, url);
    if (!await file.exists()) return null;
    // Used as the LRU timestamp when pruning.
    try {
      await file.setLastModified(_clock());
    } on FileSystemException {
      // A read-only cache still serves the image; ignore the timestamp.
    }
    return file;
  }

  /// Atomically stores [bytes] for [url] and prunes the cache to [maxBytes].
  ///
  /// Pass the [generation] observed before the download; a mismatch means
  /// [clear] ran meanwhile and the write is rejected.
  Future<File> save(
    String account,
    String url,
    List<int> bytes, {
    int? generation,
  }) async {
    final expected = generation ?? _generation;
    final file = fileFor(account, url);
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    final committed = await part.rename(file.path);
    if (expected != _generation) {
      try {
        await committed.delete();
      } on FileSystemException {
        // Already removed by clear().
      }
      throw StateError('Image cache cleared during download');
    }
    await _prune();
    return committed;
  }

  Future<void> clear() async {
    _generation++;
    if (await _dir.exists()) {
      await _dir.delete(recursive: true);
    }
  }

  Future<void> _prune() async {
    if (!await _dir.exists()) return;
    final files = <File>[];
    var total = 0;
    await for (final entity in _dir.list(recursive: true, followLinks: false)) {
      if (entity is! File || entity.path.endsWith('.part')) continue;
      try {
        total += await entity.length();
        files.add(entity);
      } on FileSystemException {
        // File disappeared while scanning.
      }
    }
    if (total <= maxBytes) return;

    final aged = <({File file, DateTime modified, int size})>[];
    for (final file in files) {
      try {
        final stat = await file.stat();
        aged.add((file: file, modified: stat.modified, size: stat.size));
      } on FileSystemException {
        // Ignore entries that vanished.
      }
    }
    aged.sort((a, b) => a.modified.compareTo(b.modified));
    for (final entry in aged) {
      if (total <= maxBytes) break;
      try {
        await entry.file.delete();
        total -= entry.size;
      } on FileSystemException {
        // Already gone.
      }
    }
  }
}
