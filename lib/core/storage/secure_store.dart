import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over platform encrypted key-value storage.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<Map<String, String>> readAll();
}

/// Marks that Keychain items were rewritten with [KeychainAccessibility.first_unlock].
const String appleAccessibilityMarker = '__accessibility_v2';

/// Production [SecureStore] backed by `flutter_secure_storage`.
class FlutterSecureStore implements SecureStore {
  FlutterSecureStore([
    FlutterSecureStorage? storage,
    FlutterSecureStorage? legacy,
  ]) : _storage = storage ?? const FlutterSecureStorage(iOptions: appleOptions),
       _legacy = legacy ?? const FlutterSecureStorage();

  /// Background notification checks run while the phone is locked, so items
  /// must stay readable after the first unlock (the default is "unlocked").
  static const IOSOptions appleOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  final FlutterSecureStorage _storage;

  /// Same storage with the plugin's default options, used only to migrate
  /// items written before [appleOptions].
  final FlutterSecureStorage _legacy;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<Map<String, String>> readAll() async {
    final all = await _storage.readAll();
    return {
      for (final e in all.entries)
        if (e.key != appleAccessibilityMarker) e.key: e.value,
    };
  }

  /// One-time iOS migration of existing items to [appleOptions].
  ///
  /// Each old item is deleted before its replacement is written: iOS keys
  /// generic passwords by service and account, so the new write would collide
  /// with the old item. A crash in between costs one sign-in, never a token
  /// readable by the wrong accessibility class.
  Future<void> migrateAppleAccessibility() async {
    if (await _storage.read(key: appleAccessibilityMarker) != null) return;
    final old = await _legacy.readAll();
    for (final e in old.entries) {
      await _legacy.delete(key: e.key);
      await _storage.write(key: e.key, value: e.value);
    }
    await _storage.write(key: appleAccessibilityMarker, value: '1');
  }
}
