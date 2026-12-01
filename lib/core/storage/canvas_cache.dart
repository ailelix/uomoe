import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// A cached Canvas API response together with its storage timestamp.
class CacheEntry {
  const CacheEntry({required this.body, required this.storedAt});

  final String body;
  final DateTime storedAt;

  bool isFresh(
    DateTime now, {
    Duration freshFor = const Duration(hours: 1),
  }) {
    return now.difference(storedAt) <= freshFor;
  }
}

class _IndexRecord {
  _IndexRecord({
    required this.storedAt,
    required this.lastAccess,
    required this.size,
  });

  final DateTime storedAt;
  DateTime lastAccess;
  final int size;

  factory _IndexRecord.fromJson(Map<String, Object?> json) => _IndexRecord(
        storedAt: DateTime.parse(json['storedAt'] as String),
        lastAccess: DateTime.parse(json['lastAccess'] as String),
        size: (json['size'] as num).toInt(),
      );

  Map<String, Object?> toJson() => {
        'storedAt': storedAt.toUtc().toIso8601String(),
        'lastAccess': lastAccess.toUtc().toIso8601String(),
        'size': size,
      };
}

/// Disk-backed LRU cache for Canvas GET responses.
class CanvasCache {
  CanvasCache(
    this._dir, {
    this.maxBytes = 20971520,
    this.freshFor = const Duration(hours: 1),
    this.usableFor = const Duration(days: 14),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Directory _dir;
  final int maxBytes;
  final Duration freshFor;
  final Duration usableFor;
  final DateTime Function() _clock;

  final Map<String, _IndexRecord> _index = {};
  bool _loaded = false;
  Future<void> _queue = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  File get _indexFile => File('${_dir.path}${Platform.pathSeparator}index.json');

  File _entryFile(String key) {
    final hash = sha256.convert(utf8.encode(key)).toString();
    return File('${_dir.path}${Platform.pathSeparator}$hash');
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    if (!await _dir.exists()) {
      await _dir.create(recursive: true);
    }
    final file = _indexFile;
    if (!await file.exists()) return;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          if (entry.key is String && entry.value is Map) {
            try {
              _index[entry.key as String] = _IndexRecord.fromJson(
                (entry.value as Map).cast<String, Object?>(),
              );
            } catch (_) {
              // Skip malformed index item.
            }
          }
        }
      }
    } catch (_) {
      _index.clear();
    }
  }

  Future<void> _saveIndex() async {
    if (!await _dir.exists()) {
      await _dir.create(recursive: true);
    }
    final tmp = File('${_indexFile.path}.tmp');
    final encoded = jsonEncode({
      for (final entry in _index.entries) entry.key: entry.value.toJson(),
    });
    await tmp.writeAsString(encoded, flush: true);
    await tmp.rename(_indexFile.path);
  }

  Future<void> _deleteEntryFile(String key) async {
    final file = _entryFile(key);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<CacheEntry?> get(String key) {
    return _serialized(() async {
      await _ensureLoaded();
      final record = _index[key];
      if (record == null) return null;

      final now = _clock();
      if (now.difference(record.storedAt) > usableFor) {
        _index.remove(key);
        await _deleteEntryFile(key);
        await _saveIndex();
        return null;
      }

      final file = _entryFile(key);
      if (!await file.exists()) {
        _index.remove(key);
        await _saveIndex();
        return null;
      }

      try {
        final bytes = await file.readAsBytes();
        if (bytes.length != record.size) {
          _index.remove(key);
          await _deleteEntryFile(key);
          await _saveIndex();
          return null;
        }
        final body = utf8.decode(bytes);
        record.lastAccess = now;
        await _saveIndex();
        return CacheEntry(body: body, storedAt: record.storedAt);
      } catch (_) {
        _index.remove(key);
        await _deleteEntryFile(key);
        await _saveIndex();
        return null;
      }
    });
  }

  Future<void> put(String key, String body) {
    return _serialized(() async {
      await _ensureLoaded();
      final bytes = utf8.encode(body);
      final size = bytes.length;

      _index.remove(key);
      await _deleteEntryFile(key);

      if (size > maxBytes) {
        await _saveIndex();
        return;
      }

      var total = _index.values.fold<int>(0, (sum, r) => sum + r.size);
      if (total + size > maxBytes) {
        final byAge = _index.entries.toList()
          ..sort((a, b) => a.value.lastAccess.compareTo(b.value.lastAccess));
        for (final victim in byAge) {
          if (total + size <= maxBytes) break;
          _index.remove(victim.key);
          await _deleteEntryFile(victim.key);
          total -= victim.value.size;
        }
      }

      final now = _clock();
      final file = _entryFile(key);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);

      _index[key] = _IndexRecord(storedAt: now, lastAccess: now, size: size);
      await _saveIndex();
    });
  }

  Future<void> invalidateWhere(bool Function(String key) test) {
    return _serialized(() async {
      await _ensureLoaded();
      final toRemove = _index.keys.where(test).toList();
      if (toRemove.isEmpty) return;
      for (final key in toRemove) {
        _index.remove(key);
        await _deleteEntryFile(key);
      }
      await _saveIndex();
    });
  }

  Future<void> clear() {
    return _serialized(() async {
      _index.clear();
      _loaded = true;
      if (await _dir.exists()) {
        await _dir.delete(recursive: true);
      }
    });
  }
}
