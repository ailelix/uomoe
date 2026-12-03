import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';
import 'package:uomoe/core/storage/core_storage.dart';
import 'package:uomoe/core/storage/download_store.dart';
import 'package:uomoe/core/storage/image_cache_store.dart';
import 'package:uomoe/core/storage/session_store.dart';
import 'package:uomoe/core/storage/video_download_store.dart';

import '../../support/memory_secure_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late CoreStorage storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('core_storage_test_');
    storage = CoreStorage.forTesting(
      sessions: SessionStore(MemorySecureStore()),
      canvasCache: CanvasCache(Directory('${tempDir.path}/cache')),
      downloads: DownloadStore(Directory('${tempDir.path}/downloads')),
      videoDownloads: VideoDownloadStore(
        Directory('${tempDir.path}/video_downloads'),
      ),
      imageCache: ImageCacheStore(Directory('${tempDir.path}/image_cache')),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'clearService(canvas) clears canvas sessions, cache, and downloads only',
    () async {
      await storage.sessions.write(Service.canvas, SessionSlots.token, {
        't': 'c',
      });
      await storage.sessions.write(Service.resourceBooker, SessionSlots.token, {
        't': 'rb',
      });
      await storage.canvasCache.put('1|courses', '[]');
      await storage.downloads.save(
        1,
        'notes.txt',
        (f) => f.writeAsString('hi'),
      );
      await storage.videoDownloads.save(
        'lecture-1',
        'Lecture 1',
        (f) => f.writeAsBytes([1, 2, 3]),
      );
      await storage.imageCache.save('user-1', 'https://example.com/a.png', [1]);

      await storage.clearService(Service.canvas);

      expect(
        await storage.sessions.read(Service.canvas, SessionSlots.token),
        isNull,
      );
      expect(await storage.canvasCache.get('1|courses'), isNull);
      expect(await storage.downloads.list(), isEmpty);
      expect(await storage.videoDownloads.list(), isEmpty);
      expect(
        await storage.imageCache.find('user-1', 'https://example.com/a.png'),
        isNull,
      );
      expect(
        await storage.sessions.read(Service.resourceBooker, SessionSlots.token),
        {'t': 'rb'},
      );
    },
  );

  test(
    'clearService(resourceBooker) leaves canvas cache and downloads intact',
    () async {
      await storage.sessions.write(Service.canvas, SessionSlots.token, {
        't': 'c',
      });
      await storage.sessions.write(Service.resourceBooker, SessionSlots.token, {
        't': 'rb',
      });
      await storage.canvasCache.put('1|courses', '[]');
      await storage.downloads.save(
        1,
        'notes.txt',
        (f) => f.writeAsString('hi'),
      );
      await storage.videoDownloads.save(
        'lecture-1',
        'Lecture 1',
        (f) => f.writeAsBytes([1, 2, 3]),
      );
      await storage.imageCache.save('user-1', 'https://example.com/a.png', [1]);

      await storage.clearService(Service.resourceBooker);

      expect(
        await storage.sessions.read(Service.resourceBooker, SessionSlots.token),
        isNull,
      );
      expect(await storage.sessions.read(Service.canvas, SessionSlots.token), {
        't': 'c',
      });
      expect(await storage.canvasCache.get('1|courses'), isNotNull);
      expect(await storage.downloads.find(1), isNotNull);
      expect(await storage.videoDownloads.find('lecture-1'), isNotNull);
      expect(
        await storage.imageCache.find('user-1', 'https://example.com/a.png'),
        isNotNull,
      );
    },
  );
}
