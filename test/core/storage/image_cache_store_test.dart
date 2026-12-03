import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/storage/image_cache_store.dart';

void main() {
  late Directory tempDir;
  late ImageCacheStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('image_cache_test_');
    store = ImageCacheStore(Directory('${tempDir.path}/images'));
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('partitions files by account', () async {
    const url = 'https://canvas.manchester.ac.uk/files/1/preview';
    await store.save('user-1', url, [1, 2, 3]);
    await store.save('user-2', url, [4, 5, 6]);

    final first = await store.find('user-1', url);
    final second = await store.find('user-2', url);
    expect(first, isNotNull);
    expect(second, isNotNull);
    expect(first!.path, isNot(second!.path));
    expect(await first.readAsBytes(), [1, 2, 3]);
    expect(await second.readAsBytes(), [4, 5, 6]);
    expect(
      await store.find('user-3', url),
      isNull,
      reason: 'another account must not see either entry',
    );
  });

  test('prunes the oldest entries when over the size budget', () async {
    final small = ImageCacheStore(
      Directory('${tempDir.path}/small'),
      maxBytes: 10,
      clock: () => DateTime.utc(2026, 1, 1),
    );
    await small.save('user-1', 'https://example.com/a', List.filled(6, 1));
    final oldest = await small.find('user-1', 'https://example.com/a');
    await oldest!.setLastModified(DateTime.utc(2020));
    await small.save('user-1', 'https://example.com/b', List.filled(6, 2));

    expect(await small.find('user-1', 'https://example.com/a'), isNull);
    expect(await small.find('user-1', 'https://example.com/b'), isNotNull);
  });

  test('a download from before clear cannot repopulate the cache', () async {
    const url = 'https://canvas.manchester.ac.uk/files/1/preview';
    final generation = store.generation;
    await store.clear();

    expect(
      () => store.save('user-1', url, [1], generation: generation),
      throwsA(isA<StateError>()),
    );
    expect(await store.find('user-1', url), isNull);
  });

  test('clear removes every account partition', () async {
    await store.save('user-1', 'https://example.com/a', [1]);
    await store.save('user-2', 'https://example.com/b', [2]);

    await store.clear();

    expect(await store.find('user-1', 'https://example.com/a'), isNull);
    expect(await store.find('user-2', 'https://example.com/b'), isNull);
  });
}
