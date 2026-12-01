import 'dart:io';

import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/storage/canvas_cache.dart';

void main() {
  late Directory tempDir;
  late DateTime now;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('canvas_cache_test_');
    now = DateTime.utc(2026, 12, 1, 10, 0, 0);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  CanvasCache createCache({int maxBytes = 20971520}) => CanvasCache(
        tempDir,
        maxBytes: maxBytes,
        clock: () => now,
      );

  test('put then get returns body and reports freshness accurately', () async {
    final cache = createCache();
    await cache.put('1|https://c/courses', '{"ok":true}');

    final hit = await cache.get('1|https://c/courses');
    expect(hit, isNotNull);
    expect(hit!.body, '{"ok":true}');
    expect(hit.isFresh(now.add(const Duration(minutes: 59))), isTrue);
    expect(hit.isFresh(now.add(const Duration(minutes: 61))), isFalse);
  });

  test('expired entry past 14 days returns null and removes file', () async {
    final cache = createCache();
    const key = '1|https://c/old';
    await cache.put(key, 'old-body');

    now = now.add(const Duration(days: 14, minutes: 1));
    expect(await cache.get(key), isNull);

    final hash = sha256.convert(utf8.encode(key)).toString();
    expect(await File('${tempDir.path}/$hash').exists(), isFalse);
  });

  test('evicts least-recently-read entry when exceeding maxBytes', () async {
    final cache = createCache(maxBytes: 100);
    final body40 = 'a' * 40;

    await cache.put('k1', body40);
    now = now.add(const Duration(seconds: 1));
    await cache.put('k2', body40);
    now = now.add(const Duration(seconds: 1));

    // Read k1 so k2 becomes the least-recently-accessed.
    expect((await cache.get('k1'))?.body, body40);

    now = now.add(const Duration(seconds: 1));
    await cache.put('k3', body40);

    expect(await cache.get('k1'), isNotNull);
    expect(await cache.get('k2'), isNull);
    expect(await cache.get('k3'), isNotNull);
  });

  test('invalidateWhere removes only matching keys', () async {
    final cache = createCache();
    await cache.put('1|courses/1/assignments/5', 'a5');
    await cache.put('1|courses/1/assignments/6', 'a6');

    await cache.invalidateWhere((k) => k.contains('/assignments/5'));

    expect(await cache.get('1|courses/1/assignments/5'), isNull);
    expect((await cache.get('1|courses/1/assignments/6'))?.body, 'a6');
  });

  test('missing or truncated entry file is treated as miss and allows re-put', () async {
    final cache = createCache();
    const key1 = '1|missing';
    const key2 = '1|truncated';
    await cache.put(key1, 'hello');
    await cache.put(key2, 'hello world');

    final f1 = File('${tempDir.path}/${sha256.convert(utf8.encode(key1))}');
    await f1.delete();

    final f2 = File('${tempDir.path}/${sha256.convert(utf8.encode(key2))}');
    await f2.writeAsString('hel');

    expect(await cache.get(key1), isNull);
    expect(await cache.get(key2), isNull);

    await cache.put(key1, 'recovered');
    expect((await cache.get(key1))?.body, 'recovered');
  });

  test('persists index across CanvasCache instances', () async {
    final cache1 = createCache();
    await cache1.put('1|persisted', 'data');

    final cache2 = createCache();
    expect((await cache2.get('1|persisted'))?.body, 'data');
  });
}
