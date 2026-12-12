import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/background/background_refresh.dart';
import 'package:driver_scorecard/core/db/app_database.dart';
import 'package:driver_scorecard/core/db/database_key.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/pinned_roots.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/records/data/records_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../support/fake_adapter.dart';

final _me = {
  'data': {
    'display_name': 'Driver 7',
    'areas': ['fuel', 'safety'],
  },
};
final _perf = {
  'data': {'areas': <Object>[]},
};
final _records = {
  'data': [
    {'id': 1, 'check': 'tank_balance', 'day': '2025-05-01'},
  ],
  'meta': {'page': 1, 'pageSize': 20, 'total': 1},
};

void main() {
  group('database key', () {
    test('is 256 random bits, made once and kept in the vault', () async {
      final vault = MemoryVault();
      final key = DatabaseKey(vault, random: Random(1));
      final first = await key.read();
      expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(await key.read(), first);
      expect(vault.values[DatabaseKey.vaultKey], first);
    });

    test('only a 256-bit hex key reaches the SQL statement', () {
      expect(
        () => DatabaseKey.pragma("abc'; DROP TABLE x; --"),
        throwsA(isA<ArgumentError>()),
      );
      expect(DatabaseKey.pragma('a' * 64), contains("hexkey = '${'a' * 64}'"));
    });
  });

  group('encrypted cache (SQLite3 Multiple Ciphers)', () {
    late Directory dir;
    late File file;
    final key = DatabaseKey.pragma('1f' * 32);
    final otherKey = DatabaseKey.pragma('2e' * 32);

    setUp(() {
      dir = Directory.systemTemp.createTempSync('cache_test');
      file = File('${dir.path}/cache.sqlite');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<void> writeEntry() async {
      final db = AppDatabase(
        NativeDatabase(file, setup: (db) => AppDatabase.unlock(db, key)),
      );
      await DriftResponseCache(db).write(
        CachedResponse(
          key: '/me',
          body: '{"name":"Driver 7"}',
          fetchedAt: DateTime(2026),
        ),
      );
      await db.close();
    }

    test('the file is unreadable without the key', () async {
      await writeEntry();
      expect(
        file.readAsStringSync(encoding: latin1),
        isNot(contains('Driver 7')),
      );
      final plain = sqlite3.open(file.path);
      addTearDown(plain.close);
      expect(
        () => plain.select('SELECT * FROM sqlite_master'),
        throwsA(isA<SqliteException>()),
      );
    });

    test('reads back with the key', () async {
      await writeEntry();
      final db = AppDatabase(
        NativeDatabase(file, setup: (db) => AppDatabase.unlock(db, key)),
      );
      addTearDown(db.close);
      final entry = await DriftResponseCache(db).read('/me');
      expect(entry!.body, contains('Driver 7'));
    });

    test('a file the key cannot open is dropped, not fatal', () async {
      await writeEntry();
      AppDatabase.openableOrDeleted(file, key);
      expect(file.existsSync(), isTrue, reason: 'right key keeps it');
      AppDatabase.openableOrDeleted(file, otherKey);
      expect(file.existsSync(), isFalse, reason: 'wrong key drops it');
    });
  });

  group('session and the vault', () {
    late FakeAdapter adapter;
    late MemoryVault vault;
    late SessionManager session;

    setUp(() async {
      adapter = FakeAdapter((o) async {
        final body = o.data;
        return switch (o.path) {
          '/auth/login' => jsonBody(tokens('A1', 'R1')),
          '/auth/refresh' => jsonBody(
            tokens(
              'A-${body['refresh_token']}',
              'next-${body['refresh_token']}',
            ),
          ),
          _ => jsonBody(null),
        };
      });
      vault = MemoryVault();
      session = SessionManager(
        authDio: ApiClient.auth(adapter: adapter),
        vault: vault,
      );
      await session.signIn(username: 'u', password: 'p');
    });

    test('signing out keeps the cache key', () async {
      await vault.write(DatabaseKey.vaultKey, 'k');
      await session.signOut();
      expect(vault.values.keys, [DatabaseKey.vaultKey]);
    });

    test('refresh uses the token the background run rotated', () async {
      // The background run spent R1 and stored R2.
      await vault.write('refresh_token', 'R2');
      await session.refresh();
      final sent = adapter.requests.last.data as Map;
      expect(sent['refresh_token'], 'R2');
    });
  });

  group('background refresh', () {
    late FakeAdapter adapter;
    late MemoryResponseCache cache;
    late SessionManager session;
    late Dio dio;
    var online = true;
    var recordsFail = false;

    setUp(() async {
      online = true;
      recordsFail = false;
      adapter = FakeAdapter((o) async {
        if (!online) {
          throw DioException.connectionError(requestOptions: o, reason: 'x');
        }
        return switch (o.path) {
          '/auth/login' => jsonBody(tokens('A1', 'R1')),
          '/auth/refresh' => jsonBody(tokens('A2', 'R2')),
          '/me' => jsonBody(_me),
          final p when p.endsWith('/records') =>
            recordsFail
                ? (throw DioException.connectionError(
                    requestOptions: o,
                    reason: 'x',
                  ))
                : jsonBody(_records),
          _ => jsonBody(_perf),
        };
      });
      cache = MemoryResponseCache();
      final vault = MemoryVault();
      // Signed in earlier, in the app; the background run starts cold.
      await SessionManager(
        authDio: ApiClient.auth(adapter: adapter),
        vault: vault,
      ).signIn(username: 'u', password: 'p');
      session = SessionManager(
        authDio: ApiClient.auth(adapter: adapter),
        vault: vault,
      );
      dio = ApiClient.data(
        session: session,
        cache: cache,
        adapter: adapter,
        retry: RetryInterceptor(sleep: (_) async {}),
      );
    });

    Future<bool> run({bool appOpen = false}) => BackgroundRefresh.run(
      session: session,
      cache: cache,
      dio: dio,
      appIsOpen: () => appOpen,
    );

    test('fills the cache from the server', () async {
      expect(await run(), isTrue);
      expect(cache.entries.keys, containsAll(['/me', '/me/performance']));
    });

    test('also saves page 1 of records for each area', () async {
      expect(await run(), isTrue);
      for (final area in [Area.fuel, Area.safety]) {
        final key = RecordsRepository.cacheKey(RecordsQuery(area: area), 1);
        expect(cache.entries.keys, contains(key));
      }
    });

    test('a records failure does not make WorkManager retry', () async {
      recordsFail = true;
      expect(await run(), isTrue);
      expect(cache.entries.keys, containsAll(['/me', '/me/performance']));
    });

    test('does nothing while the app is open', () async {
      adapter.requests.clear();
      expect(await run(appOpen: true), isTrue);
      expect(adapter.requests, isEmpty);
    });

    test('asks WorkManager to retry when offline', () async {
      online = false;
      expect(await run(), isFalse);
    });

    test('does nothing when signed out', () async {
      await session.restore();
      await session.signOut();
      adapter.requests.clear();
      expect(await run(), isTrue);
      expect(adapter.requests.where((r) => r.path != '/auth/logout'), isEmpty);
    });
  });

  test('pinned roots: four ISRG roots, loadable as the only trust', () {
    expect('BEGIN CERTIFICATE'.allMatches(PinnedRoots.pem), hasLength(4));
    expect(PinnedRoots.context, returnsNormally);
  });
}
