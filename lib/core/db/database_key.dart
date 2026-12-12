import 'dart:math';

import '../auth/secure_vault.dart';

/// The key that encrypts the on-device cache with SQLCipher.
///
/// 32 random bytes, made on first launch and kept in the platform's secret
/// store (Android Keystore), never in the database file or in the app.
/// Signing out clears the cache, not the key.
class DatabaseKey {
  DatabaseKey(this._vault, {Random? random})
    : _random = random ?? Random.secure();

  static const vaultKey = 'cache_db_key';

  final SecureVault _vault;
  final Random _random;

  /// The key as 64 hex characters, created and stored if missing.
  Future<String> read() async {
    final stored = await _vault.read(vaultKey);
    if (stored != null && _valid.hasMatch(stored)) return stored;
    final hex = [for (var i = 0; i < 32; i++) _random.nextInt(256)]
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    await _vault.write(vaultKey, hex);
    return hex;
  }

  static final _valid = RegExp(r'^[0-9a-f]{64}$');

  /// The SQLCipher statement that unlocks a database with [hex].
  ///
  /// A raw 256-bit key (`x'…'`), so SQLCipher skips its slow password
  /// stretching: the key is already random.
  static String pragma(String hex) {
    if (!_valid.hasMatch(hex)) throw ArgumentError('Not a 256-bit hex key.');
    return "PRAGMA key = \"x'$hex'\";";
  }
}
