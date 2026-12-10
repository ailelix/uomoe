import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:uomoe/core/storage/secure_store.dart';

class _MockStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockStorage storage;
  late _MockStorage legacy;
  late FlutterSecureStore store;

  setUp(() {
    storage = _MockStorage();
    legacy = _MockStorage();
    store = FlutterSecureStore(storage, legacy);
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((_) async {});
    when(() => legacy.delete(key: any(named: 'key'))).thenAnswer((_) async {});
  });

  test('migration rewrites entries with first_unlock and runs once', () async {
    when(() => storage.read(key: appleAccessibilityMarker))
        .thenAnswer((_) async => null);
    when(() => legacy.readAll())
        .thenAnswer((_) async => {'canvas.token': 't', 'canvas.client': 'c'});

    await store.migrateAppleAccessibility();

    // Old item removed before the new one is written: iOS keys generic
    // passwords by service+account, so writing first would collide.
    verifyInOrder([
      () => legacy.delete(key: 'canvas.token'),
      () => storage.write(key: 'canvas.token', value: 't'),
    ]);
    verify(() => legacy.delete(key: 'canvas.client')).called(1);
    verify(() => storage.write(key: 'canvas.client', value: 'c')).called(1);
    verify(() => storage.write(key: appleAccessibilityMarker, value: '1'))
        .called(1);

    when(() => storage.read(key: appleAccessibilityMarker))
        .thenAnswer((_) async => '1');
    await store.migrateAppleAccessibility();
    verify(() => legacy.readAll()).called(1);
  });

  test('readAll hides the migration marker', () async {
    when(() => storage.readAll())
        .thenAnswer((_) async => {appleAccessibilityMarker: '1', 'k': 'v'});

    expect(await store.readAll(), {'k': 'v'});
  });

  test('production storage uses first_unlock on Apple platforms', () {
    final options = FlutterSecureStore.appleOptions;
    expect(options.accessibility, KeychainAccessibility.first_unlock);
  });
  test(
    'failed rewrite restores the legacy item and migration continues',
    () async {
      when(() => storage.read(key: appleAccessibilityMarker))
          .thenAnswer((_) async => null);
      when(() => legacy.readAll())
          .thenAnswer((_) async => {'a': '1', 'b': '2'});
      when(() => storage.write(key: 'a', value: '1'))
          .thenThrow(Exception('keychain error'));
      when(
        () => legacy.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((_) async {});

      await store.migrateAppleAccessibility();

      verify(() => legacy.write(key: 'a', value: '1')).called(1);
      verify(() => storage.write(key: 'b', value: '2')).called(1);
      verify(() => storage.write(key: appleAccessibilityMarker, value: '1'))
          .called(1);
    },
  );

  test('migration never throws', () async {
    when(() => storage.read(key: appleAccessibilityMarker))
        .thenThrow(Exception('keychain locked'));

    await expectLater(store.migrateAppleAccessibility(), completes);
  });
}
