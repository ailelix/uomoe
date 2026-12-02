import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/storage/video_download_store.dart';

void main() {
  late Directory tempDir;
  late VideoDownloadStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('video_download_store_test_');
    store = VideoDownloadStore(tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('save, find, list newest first, delete, and clear lifecycle', () async {
    final first = await store.save(
      'lecture-00000000-097c-a479-0000-01a1103a0400',
      'First lecture',
      (target) async => target.writeAsBytes([1, 2, 3]),
      captionsVtt: 'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHi\n',
    );
    expect(first.key, 'lecture-00000000-097c-a479-0000-01a1103a0400');
    expect(first.title, 'First lecture');
    expect(first.size, 3);
    expect(first.captions, isNotNull);
    expect(await first.video.readAsBytes(), [1, 2, 3]);
    expect(
      await first.captions!.readAsString(),
      'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHi\n',
    );

    // Ensure distinct timestamp so newest-first ordering is deterministic.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final second = await store.save(
      'studio-86631-5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107',
      'Studio video',
      (target) async => target.writeAsBytes([4, 5, 6, 7]),
    );
    expect(second.captions, isNull);

    final found = await store.find(first.key);
    expect(found, isNotNull);
    expect(found!.title, 'First lecture');
    expect(found.size, 3);
    expect(found.captions?.path, first.captions?.path);

    final listed = await store.list();
    expect(listed.map((e) => e.key), [second.key, first.key]);

    await store.delete(first.key);
    expect(await store.find(first.key), isNull);
    expect((await store.list()).map((e) => e.key), [second.key]);

    await store.clear();
    expect(await store.list(), isEmpty);
  });

  test('rejects invalid keys with ArgumentError', () async {
    await expectLater(
      store.save('../x', 'Bad', (t) async => t.writeAsBytes([1])),
      throwsArgumentError,
    );
    await expectLater(
      store.save('a/b', 'Bad', (t) async => t.writeAsBytes([1])),
      throwsArgumentError,
    );
    await expectLater(store.find('../x'), throwsArgumentError);
    await expectLater(store.delete('a/b'), throwsArgumentError);
  });

  test('failed writer leaves no .part or half-written folder', () async {
    const key = 'lecture-11111111-1111-1111-1111-111111111111';
    await expectLater(
      store.save(key, 'Broken', (target) async {
        await target.writeAsBytes([1, 2]);
        throw StateError('network dropped');
      }),
      throwsStateError,
    );

    expect(await store.find(key), isNull);
    expect(await store.list(), isEmpty);
    final keyDir = Directory('${tempDir.path}${Platform.pathSeparator}$key');
    expect(await keyDir.exists(), isFalse);
  });
}
