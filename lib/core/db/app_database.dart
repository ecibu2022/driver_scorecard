import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../network/response_cache.dart';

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

  /// The on-device database, in app-private storage (excluded from backup).
  factory AppDatabase.open() => AppDatabase(
    LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
        File(p.join(dir.path, 'driver_scorecard.sqlite')),
      );
    }),
  );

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
