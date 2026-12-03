import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/storage/image_cache_store.dart';
import 'package:uomoe/features/html/disk_cached_image.dart';

void main() {
  test('cache identity includes the signed-in account', () {
    final store = ImageCacheStore(Directory.systemTemp);
    const url = 'https://canvas.manchester.ac.uk/files/1/preview';
    final first = DiskCachedNetworkImage(
      cache: store,
      account: 'user-1',
      url: url,
      headers: const {'Authorization': 'Bearer a'},
    );
    final sameUser = DiskCachedNetworkImage(
      cache: store,
      account: 'user-1',
      url: url,
      headers: const {'Authorization': 'Bearer refreshed'},
    );
    final otherUser = DiskCachedNetworkImage(
      cache: store,
      account: 'user-2',
      url: url,
    );

    expect(first, sameUser);
    expect(first.hashCode, sameUser.hashCode);
    expect(first, isNot(otherUser));
  });
}
