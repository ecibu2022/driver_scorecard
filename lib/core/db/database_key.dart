import 'dart:math';

import '../auth/secure_vault.dart';

/// The key that encrypts the on-device cache (SQLite3 Multiple Ciphers,
/// ChaCha20-Poly1305).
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

  /// The statements that unlock a database with [hex]: ChaCha20-Poly1305,
  /// keyed with the 256 random bits as they are.
  ///
  /// Password stretching is turned down to one round: it exists to slow
  /// down guessing a human password, and a random 256-bit key can't be
  /// guessed. Stretching would only delay opening the cache at start-up.
  static String pragma(String hex) {
    if (!_valid.hasMatch(hex)) throw ArgumentError('Not a 256-bit hex key.');
    return "PRAGMA cipher = 'chacha20'; "
        'PRAGMA kdf_iter = 1; '
        "PRAGMA hexkey = '$hex';";
  }
}
