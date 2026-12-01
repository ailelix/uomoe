import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../common/service.dart';
import 'canvas_cache.dart';
import 'download_store.dart';
import 'secure_store.dart';
import 'session_store.dart';

/// Facade over all on-device storage used by `core`.
class CoreStorage {
  CoreStorage._({
    required this.sessions,
    required this.canvasCache,
    required this.downloads,
  });

  @visibleForTesting
  CoreStorage.forTesting({
    required this.sessions,
    required this.canvasCache,
    required this.downloads,
  });

  final SessionStore sessions;
  final CanvasCache canvasCache;
  final DownloadStore downloads;

  static Future<CoreStorage> open({SecureStore? secureStore}) async {
    final support = await getApplicationSupportDirectory();
    final sep = Platform.pathSeparator;
    final coreRoot = '${support.path}${sep}core';
    return CoreStorage._(
      sessions: SessionStore(secureStore ?? FlutterSecureStore()),
      canvasCache: CanvasCache(Directory('$coreRoot${sep}cache')),
      downloads: DownloadStore(Directory('$coreRoot${sep}downloads')),
    );
  }

  Future<void> clearService(Service service) async {
    await sessions.clear(service);
    if (service == Service.canvas) {
      await canvasCache.clear();
      await downloads.clear();
    }
  }
}
