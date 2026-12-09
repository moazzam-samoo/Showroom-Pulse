import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small secrets on the phone.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Android's Keystore-backed secure storage (not in backups).
class SecureSecretStore implements SecretStore {
  SecureSecretStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Kept in memory (tests, previews).
class MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// The App Lock PIN (M5): a PBKDF2-SHA256 hash with a random salt, never
/// the PIN itself. Stored as `v1$<iterations>$<salt>$<hash>` (base64).
class PinStore {
  PinStore(this._secrets, {this.iterations = 20000});

  /// In memory with a quick hash (tests, previews).
  factory PinStore.memory() => PinStore(MemorySecretStore(), iterations: 1000);

  final SecretStore _secrets;
  final int iterations;
  static const key = 'app_lock_pin';

  Future<List<int>> _hash(String pin, List<int> salt, int rounds) async {
    final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: rounds, bits: 256);
    final k = await kdf.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    return k.extractBytes();
  }

  Future<void> save(String pin) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final hash = await _hash(pin, salt, iterations);
    await _secrets.write(key, 'v1\$$iterations\$${base64Encode(salt)}\$${base64Encode(hash)}');
  }

  Future<bool> verify(String pin) async {
    final stored = await _secrets.read(key);
    if (stored == null || pin.isEmpty) return false;
    final parts = stored.split('\$');
    if (parts.length != 4 || parts[0] != 'v1') return false;
    try {
      final rounds = int.parse(parts[1]);
      final want = base64Decode(parts[3]);
      final have = await _hash(pin, base64Decode(parts[2]), rounds);
      if (have.length != want.length) return false;
      var diff = 0;
      for (var i = 0; i < want.length; i++) {
        diff |= have[i] ^ want[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> get isSet async => (await _secrets.read(key)) != null;

  Future<void> clear() => _secrets.delete(key);
}
// Authored by: Moazzam Samoo
