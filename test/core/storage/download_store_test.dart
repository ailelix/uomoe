import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/storage/download_store.dart';

void main() {
  late Directory tempDir;
  late DownloadStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('download_store_test_');
    store = DownloadStore(tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('save, find, list, and delete lifecycle', () async {
    final saved = await store.save(101, 'lecture.pdf', (target) async {
      await target.writeAsString('pdf-bytes');
    });

    expect(saved.fileId, 101);
    expect(saved.displayName, 'lecture.pdf');
    expect(saved.size, 9);
    expect(await saved.file.readAsString(), 'pdf-bytes');

    final found = await store.find(101);
    expect(found, isNotNull);
    expect(found!.file.path, saved.file.path);

    final listed = await store.list();
    expect(listed.map((e) => e.fileId), [101]);

    await store.delete(101);
    expect(await store.find(101), isNull);
    expect(await store.list(), isEmpty);
  });

  test('failed writer cleans up partial file and find returns null', () async {
    await expectLater(
      store.save(202, 'broken.bin', (target) async {
        await target.writeAsString('partial');
        throw StateError('network dropped');
      }),
      throwsStateError,
    );

    expect(await store.find(202), isNull);
    expect(await store.list(), isEmpty);
  });

  test('sanitizes traversal displayName inside fileId directory', () async {
    final saved = await store.save(303, '../../etc/passwd', (target) async {
      await target.writeAsString('safe');
    });

    final expectedPrefix = '${tempDir.path}${Platform.pathSeparator}303${Platform.pathSeparator}';
    expect(saved.file.path.startsWith(expectedPrefix), isTrue);
    expect(saved.file.path.contains('..'), isFalse);
  });
}
