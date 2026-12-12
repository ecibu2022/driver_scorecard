import 'package:dio/dio.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late MemoryVault vault;
  late SessionManager session;
  late Dio dio;

  /// Server state: which tokens are currently valid.
  late String validAccess;
  late Set<String> usedRefresh;
  late int refreshCount;

  setUp(() async {
    validAccess = 'A1';
    usedRefresh = {};
    refreshCount = 0;
    adapter = FakeAdapter((o) async {
      switch (o.path) {
        case '/auth/login':
          return jsonBody(tokens('A1', 'R1'));
        case '/auth/refresh':
          refreshCount++;
          final rt = (o.data as Map)['refresh_token'] as String;
          if (usedRefresh.contains(rt)) {
            return apiError(401, 'refresh_token_reused');
          }
          usedRefresh.add(rt);
          // Slow, so concurrent requests pile up behind it.
          await Future<void>.delayed(const Duration(milliseconds: 50));
          final n = refreshCount + 1;
          validAccess = 'A$n';
          return jsonBody(tokens('A$n', 'R$n'));
        default:
          if (o.headers['Authorization'] != 'Bearer $validAccess') {
            return apiError(401, 'unauthorized');
          }
          return jsonBody({
            'data': {'ok': true},
          });
      }
    });
    vault = MemoryVault();
    session = SessionManager(
      authDio: ApiClient.auth(adapter: adapter),
      vault: vault,
    );
    dio = ApiClient.data(
      session: session,
      cache: MemoryResponseCache(),
      adapter: adapter,
      retry: RetryInterceptor(sleep: (_) async {}),
    );
    await session.signIn(username: 'u', password: 'p');
  });

  test('five concurrent 401s cause exactly one refresh', () async {
    validAccess = 'revoked'; // the server stops accepting A1

    // The refresh will make A2 valid.
    final results = await Future.wait([
      for (var i = 0; i < 5; i++) dio.get<Map<String, dynamic>>('/me'),
    ]);

    expect(refreshCount, 1);
    expect(results.every((r) => r.data!['data']['ok'] == true), isTrue);
    expect(await vault.read('refresh_token'), 'R2');
  });

  test('a rejected refresh ends the session and keeps no tokens', () async {
    validAccess = 'revoked';
    usedRefresh.add('R1'); // as if another device had already used it

    final events = <SessionEvent>[];
    session.events.listen(events.add);

    await expectLater(
      dio.get<void>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => ApiFailure.from(e),
          'failure',
          isA<SessionExpiredFailure>(),
        ),
      ),
    );
    expect(session.hasSession, isFalse);
    expect(vault.values, isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(events, [SessionEvent.ended]);
  });

  test('a refresh that fails on the network keeps the session', () async {
    validAccess = 'revoked';
    final original = adapter.handler;
    adapter.handler = (o) async {
      if (o.path == '/auth/refresh') {
        throw DioException.connectionError(
          requestOptions: o,
          reason: 'offline',
        );
      }
      return original(o);
    };

    await expectLater(
      dio.get<void>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => ApiFailure.from(e),
          'failure',
          isA<OfflineFailure>(),
        ),
      ),
    );
    expect(session.hasSession, isTrue);
    expect(await vault.read('refresh_token'), 'R1');
  });
}
