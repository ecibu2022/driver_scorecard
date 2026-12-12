import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../auth/secure_vault.dart';
import '../network/response_cache.dart';
import 'database_key.dart';

part 'app_database.g.dart';

/// GET responses kept for offline use, keyed by path and query.
class HttpCacheEntries extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get etag => text().nullable()();
  TextColumn get body => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

@DriftDatabase(tables: [HttpCacheEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// The on-device database, in app-private storage (excluded from backup),
  /// encrypted with SQLite3 Multiple Ciphers. The key comes from the Keystore ([DatabaseKey]).
  factory AppDatabase.open(SecureVault vault) => AppDatabase(
    LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'driver_scorecard.sqlite'));
      final key = DatabaseKey.pragma(await DatabaseKey(vault).read());
      openableOrDeleted(file, key);
      return NativeDatabase.createInBackground(
        file,
        setup: (db) => unlock(db, key),
      );
    }),
  );

  /// Unlocks [db], and refuses to run on a plain SQLite build (which would
  /// ignore the key and store everything readable). Dart can silently fall
  /// back to the phone's own SQLite if the bundled library fails to load.
  static void unlock(Database db, String keyPragma) {
    _requireCipherBuild();
    db.execute(keyPragma);
  }

  static bool _cipherChecked = false;

  /// Asked of an in-memory database, so the answer never depends on the
  /// cache file or its key.
  static void _requireCipherBuild() {
    if (_cipherChecked) return;
    final probe = sqlite3.openInMemory();
    try {
      probe.select('SELECT sqlite3mc_version();');
      _cipherChecked = true;
    } on SqliteException {
      throw StateError(
        'SQLite3 Multiple Ciphers is not linked; refusing an unencrypted '
        'cache.',
      );
    } finally {
      probe.close();
    }
  }



  /// The cache is only a copy of server data, so a file this key can't open
  /// (from a version before encryption, or a lost key) is deleted and
  /// rebuilt on the next sync rather than blocking the app.
  @visibleForTesting
  static void openableOrDeleted(File file, String keyPragma) {
    if (!file.existsSync()) return;
    try {
      final db = sqlite3.open(file.path);
      try {
        unlock(db, keyPragma);
        db.select('SELECT count(*) FROM sqlite_master;');
      } finally {
        db.close();
      }
    } on SqliteException {
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        final f = File('${file.path}$suffix');
        if (f.existsSync()) f.deleteSync();
      }
    }
  }

  @override
  int get schemaVersion => 1;
}

class DriftResponseCache implements ResponseCache {
  DriftResponseCache(this._db);

  final AppDatabase _db;

  @override
  Future<CachedResponse?> read(String key) async {
    final row = await (_db.select(
      _db.httpCacheEntries,
    )..where((t) => t.cacheKey.equals(key))).getSingleOrNull();
    if (row == null) return null;
    return CachedResponse(
      key: row.cacheKey,
      body: row.body,
      etag: row.etag,
      fetchedAt: row.fetchedAt,
    );
  }

  @override
  Future<void> write(CachedResponse entry) => _db
      .into(_db.httpCacheEntries)
      .insertOnConflictUpdate(
        HttpCacheEntriesCompanion.insert(
          cacheKey: entry.key,
          body: entry.body,
          etag: Value(entry.etag),
          fetchedAt: entry.fetchedAt,
        ),
      );

  @override
  Future<void> clear() => _db.delete(_db.httpCacheEntries).go();
}
