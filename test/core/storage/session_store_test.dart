import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/service.dart';
import 'package:uomoe/core/storage/session_store.dart';

import '../../support/memory_secure_store.dart';

void main() {
  late MemorySecureStore secure;
  late SessionStore store;

  setUp(() {
    secure = MemorySecureStore();
    store = SessionStore(secure);
  });

  test('write and read round-trip', () async {
    await store.write(Service.canvas, SessionSlots.token, {
      'accessToken': 'tok',
      'userId': 42,
    });
    expect(await store.read(Service.canvas, SessionSlots.token), {
      'accessToken': 'tok',
      'userId': 42,
    });
  });

  test('clear removes only keys for the target service', () async {
    await store.write(Service.canvas, SessionSlots.token, {'a': 1});
    await store.write(Service.canvas, SessionSlots.client, {'b': 2});
    await store.write(Service.resourceBooker, SessionSlots.token, {'c': 3});

    await store.clear(Service.canvas);

    expect(await store.read(Service.canvas, SessionSlots.token), isNull);
    expect(await store.read(Service.canvas, SessionSlots.client), isNull);
    expect(
      await store.read(Service.resourceBooker, SessionSlots.token),
      {'c': 3},
    );
  });

  test('read of invalid JSON returns null and deletes the slot', () async {
    await secure.write('uomoe.canvas.token', '{not valid json');

    expect(await store.read(Service.canvas, SessionSlots.token), isNull);
    expect(await secure.read('uomoe.canvas.token'), isNull);
  });
}
