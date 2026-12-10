import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../common/service.dart';
import 'canvas_cache.dart';
import 'download_store.dart';
import 'image_cache_store.dart';
import 'secure_store.dart';
import 'session_store.dart';
import 'video_download_store.dart';

/// Facade over all on-device storage used by `core`.
class CoreStorage {
  CoreStorage._({
    required this.sessions,
    required this.canvasCache,
    required this.downloads,
    required this.videoDownloads,
    required this.imageCache,
  });

  @visibleForTesting
  CoreStorage.forTesting({
    required this.sessions,
    required this.canvasCache,
    required this.downloads,
    required this.videoDownloads,
    required this.imageCache,
  });

  final SessionStore sessions;
  final CanvasCache canvasCache;
  final DownloadStore downloads;
  final VideoDownloadStore videoDownloads;
  final ImageCacheStore imageCache;

  static Future<CoreStorage> open({SecureStore? secureStore}) async {
    final support = await getApplicationSupportDirectory();
    final sep = Platform.pathSeparator;
    final coreRoot = '${support.path}${sep}core';
    var store = secureStore;
    if (store == null) {
      final flutterStore = FlutterSecureStore();
      if (Platform.isIOS) await flutterStore.migrateAppleAccessibility();
      store = flutterStore;
    }
    return CoreStorage._(
      sessions: SessionStore(store),
      canvasCache: CanvasCache(Directory('$coreRoot${sep}cache')),
      downloads: DownloadStore(Directory('$coreRoot${sep}downloads')),
      videoDownloads: VideoDownloadStore(
        Directory('$coreRoot${sep}video_downloads'),
      ),
      imageCache: ImageCacheStore(
        Directory('$coreRoot${sep}image_cache'),
      ),
    );
  }

  Future<void> clearService(Service service) async {
    await sessions.clear(service);
    if (service == Service.canvas) {
      await canvasCache.clear();
      await downloads.clear();
      await videoDownloads.clear();
      await imageCache.clear();
      // Protected Canvas images must also disappear from the decoded cache.
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    }
  }
}
