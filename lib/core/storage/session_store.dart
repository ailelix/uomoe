import 'dart:convert';

import '../common/service.dart';
import 'secure_store.dart';

/// Standard slot names stored per [Service] inside [SessionStore].
abstract final class SessionSlots {
  static const token = 'token';
  static const cookies = 'cookies';
  static const credentials = 'credentials';
  static const client = 'client';
}

/// Encrypted JSON slot store partitioned by [Service].
class SessionStore {
  SessionStore(this._store);

  final SecureStore _store;

  String _key(Service service, String slot) => 'uomoe.${service.name}.$slot';
  String _prefix(Service service) => 'uomoe.${service.name}.';

  Future<Map<String, Object?>?> read(Service service, String slot) async {
    final key = _key(service, slot);
    final raw = await _store.read(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) return decoded;
      if (decoded is Map) return decoded.cast<String, Object?>();
    } on FormatException {
      // Corrupt entry: delete below so future reads stay clean.
    }
    await _store.delete(key);
    return null;
  }

  Future<void> write(
    Service service,
    String slot,
    Map<String, Object?> json,
  ) {
    return _store.write(_key(service, slot), jsonEncode(json));
  }

  Future<void> delete(Service service, String slot) {
    return _store.delete(_key(service, slot));
  }

  Future<void> clear(Service service) async {
    final prefix = _prefix(service);
    final all = await _store.readAll();
    for (final key in all.keys) {
      if (key.startsWith(prefix)) {
        await _store.delete(key);
      }
    }
  }
}
