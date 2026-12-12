import 'package:dio/dio.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/records/data/records_repository.dart';
import 'package:driver_scorecard/features/records/presentation/records_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_adapter.dart';

/// 45 driving records on the server: pages of 20, 20 and 5.
const _total = 45;

Map<String, dynamic> _page(int page, int size, {String? from}) {
  final start = (page - 1) * size;
  final count = (_total - start).clamp(0, size);
  return {
    'data': [
      for (var i = start; i < start + count; i++)
        {
          'id': 'r$i',
          'day': from ?? '2026-01-01',
          'km': 100 + i,
          'hours': 8,
          'trips': 2,
          'clocked_in': true,
        },
    ],
    'meta': {'page': page, 'pageSize': size, 'total': _total},
  };
}

void main() {
  late FakeAdapter adapter;
  late MemoryResponseCache cache;
  late RecordsRepository repo;
  var online = true;

  setUp(() async {
    online = true;
    adapter = FakeAdapter((o) async {
      if (o.path == '/auth/login') return jsonBody(tokens('A1', 'R1'));
      if (!online) {
        throw DioException.connectionError(requestOptions: o, reason: 'off');
      }
      final q = o.queryParameters;
      return jsonBody(
        _page(q['page'] as int, q['pageSize'] as int, from: q['from']),
        headers: {'etag': '"p${q['page']}"'},
      );
    });
    cache = MemoryResponseCache();
    final session = SessionManager(
      authDio: ApiClient.auth(adapter: adapter),
      vault: MemoryVault(),
    );
    await session.signIn(username: 'u', password: 'p');
    repo = RecordsRepository(
      dio: ApiClient.data(
        session: session,
        cache: cache,
        adapter: adapter,
        retry: RetryInterceptor(sleep: (_) async {}),
      ),
      cache: cache,
    );
  });

  RecordsCubit cubit() =>
      RecordsCubit(repo, const RecordsQuery(area: Area.driving));

  test('pages through every record, then stops asking', () async {
    final c = cubit();
    await c.load();
    expect(c.state.items, hasLength(20));
    expect(c.state.total, _total);
    expect(c.state.hasMore, isTrue);

    await c.loadMore();
    await c.loadMore();
    expect(c.state.items, hasLength(_total));
    expect(c.state.hasMore, isFalse);

    final before = adapter.requests.length;
    await c.loadMore();
    expect(adapter.requests.length, before, reason: 'no request past the end');
    expect(
      adapter.requests.last.queryParameters,
      containsPair('pageSize', RecordsRepository.pageSize),
    );
  });

  test('offline: pages seen before are still there', () async {
    final first = cubit();
    await first.load();
    await first.loadMore();
    await first.close();

    online = false;
    final c = cubit();
    await c.load();
    expect(c.state.items, hasLength(20), reason: 'page 1 from the phone');
    expect(c.state.failure, isA<OfflineFailure>());
    expect(c.state.savedAt, isNotNull);

    await c.loadMore();
    expect(c.state.items, hasLength(40), reason: 'page 2 from the phone');
    expect(c.state.moreFailure, isNull);

    await c.loadMore();
    expect(c.state.items, hasLength(40), reason: 'page 3 never seen');
    expect(c.state.moreFailure, isA<OfflineFailure>());
  });

  test('offline on first open: empty with a reason', () async {
    online = false;
    final c = cubit();
    await c.load();
    expect(c.state.items, isEmpty);
    expect(c.state.loading, isFalse);
    expect(c.state.failure, isA<OfflineFailure>());
  });

  test('a date range starts again from page 1 and sends the dates', () async {
    final c = cubit();
    await c.load();
    await c.loadMore();
    await c.setRange('2026-02-01', '2026-02-28');

    expect(c.state.query.isFiltered, isTrue);
    expect(c.state.items, hasLength(20));
    expect(c.state.items.first.title, '1 Feb 2026');
    final q = adapter.requests.last.queryParameters;
    expect(q['from'], '2026-02-01');
    expect(q['to'], '2026-02-28');
    expect(q['page'], 1);
  });

  test(
    'prefetch warms page 1 of every area, then opens from the phone',
    () async {
      await repo.prefetchFirstPages([Area.fuel, Area.safety, Area.unknown]);
      final paths = adapter.requests.map((r) => r.path).toList();
      expect(paths, containsAll(['/me/fuel/records', '/me/safety/records']));
      expect(paths.where((p) => p.contains('unknown')), isEmpty);

      online = false;
      final saved = await repo.cached(const RecordsQuery(area: Area.safety), 1);
      expect(saved?.items, hasLength(20));
    },
  );

  test('prefetch stops at the first network failure', () async {
    online = false;
    final before = adapter.requests.length;
    await repo.prefetchFirstPages([Area.fuel, Area.safety, Area.driving]);
    expect(
      adapter.requests.length - before,
      2, // the first area, plus its one quick reconnect retry
      reason: 'no point trying every area on a dead connection',
    );
  });

  test('each page and filter has its own cache key', () {
    const all = RecordsQuery(area: Area.fuel);
    const feb = RecordsQuery(area: Area.fuel, from: '2026-02-01');
    expect(
      RecordsRepository.cacheKey(all, 1),
      isNot(RecordsRepository.cacheKey(all, 2)),
    );
    expect(
      RecordsRepository.cacheKey(all, 1),
      isNot(RecordsRepository.cacheKey(feb, 1)),
    );
    expect(RecordsRepository.cacheKey(all, 1), startsWith('/me/fuel/records?'));
  });
}
