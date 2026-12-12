import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:driver_scorecard/features/dashboard/data/dashboard_repository.dart';
import 'package:driver_scorecard/features/dashboard/presentation/dashboard_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_adapter.dart';

final _me = {
  'data': {
    'display_name': 'Driver 7',
    'areas': ['fuel'],
    'period': {'from': '2026-01-01', 'to': '2026-03-31'},
  },
  'meta': {'data_as_of': '2026-12-10T11:29:31.498Z'},
};
final _perf = {
  'data': {
    'period': {'from': '2026-01-01', 'to': '2026-03-31'},
    'overall': null,
    'areas': [
      {'area': 'fuel', 'measures': []},
    ],
  },
  'meta': {'data_as_of': '2026-12-10T11:29:31.498Z'},
};

void main() {
  late FakeAdapter adapter;
  late MemoryResponseCache cache;
  late DashboardRepository repo;
  var online = true;

  setUp(() async {
    online = true;
    adapter = FakeAdapter((o) async {
      if (!online) {
        throw DioException.connectionError(
          requestOptions: o,
          reason: 'offline',
        );
      }
      return switch (o.path) {
        '/auth/login' => jsonBody(tokens('A1', 'R1')),
        '/me' => jsonBody(_me),
        _ => jsonBody(_perf),
      };
    });
    cache = MemoryResponseCache();
    final session = SessionManager(
      authDio: ApiClient.auth(adapter: adapter),
      vault: MemoryVault(),
    );
    await session.signIn(username: 'u', password: 'p');
    repo = DashboardRepository(
      dio: ApiClient.data(
        session: session,
        cache: cache,
        adapter: adapter,
        retry: RetryInterceptor(sleep: (_) async {}),
      ),
      cache: cache,
    );
  });

  blocTest<DashboardCubit, DashboardState>(
    'loads from the network and fills the cache',
    build: () => DashboardCubit(repo),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.snapshot!.driver.displayName, 'Driver 7');
      expect(c.state.failure, isNull);
      expect(cache.entries.keys, containsAll(['/me', '/me/performance']));
    },
  );

  blocTest<DashboardCubit, DashboardState>(
    'offline: shows saved data and says it is offline',
    setUp: () async {
      await repo.refresh(); // an earlier visit with signal
      online = false;
    },
    build: () => DashboardCubit(repo),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.snapshot!.driver.displayName, 'Driver 7');
      expect(
        c.state.snapshot!.dataAsOf,
        DateTime.parse('2026-12-10T11:29:31.498Z'),
      );
      expect(c.state.failure, isA<OfflineFailure>());
      expect(c.state.loading, isFalse);
    },
  );

  blocTest<DashboardCubit, DashboardState>(
    'offline on first launch: no data, offline failure',
    setUp: () => online = false,
    build: () => DashboardCubit(repo),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.snapshot, isNull);
      expect(c.state.failure, isA<OfflineFailure>());
    },
  );

  test('refreshes by itself when the connection comes back', () async {
    final online = StreamController<bool>();
    final cubit = DashboardCubit(repo, online: online.stream);
    addTearDown(() async {
      await cubit.close();
      await online.close();
    });
    online.add(false);
    await Future<void>.delayed(Duration.zero);
    final before = adapter.countPath('/me');
    final done = cubit.stream.firstWhere((s) => !s.loading);
    online.add(true);
    await done.timeout(const Duration(seconds: 5));
    expect(adapter.countPath('/me'), before + 1);
    expect(cubit.state.snapshot, isNotNull);
  });
}
