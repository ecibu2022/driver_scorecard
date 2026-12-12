import 'package:dio/dio.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/network/etag_interceptor.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late MemoryResponseCache cache;
  late Dio dio;
  late List<Duration> sleeps;

  Future<void> build(Handler dataHandler) async {
    adapter = FakeAdapter(
      (o) async => o.path == '/auth/login'
          ? jsonBody(tokens('A1', 'R1'))
          : dataHandler(o),
    );
    cache = MemoryResponseCache();
    sleeps = [];
    final session = SessionManager(
      authDio: ApiClient.auth(adapter: adapter),
      vault: MemoryVault(),
    );
    dio = ApiClient.data(
      session: session,
      cache: cache,
      adapter: adapter,
      retry: RetryInterceptor(sleep: (d) async => sleeps.add(d)),
    );
    await session.signIn(username: 'u', password: 'p');
  }

  test('sends If-None-Match and serves the cached body on 304', () async {
    await build((o) async {
      if (o.headers['If-None-Match'] == '"v1"') {
        return jsonBody(null, status: 304);
      }
      return jsonBody({'data': 'fresh'}, headers: {'etag': '"v1"'});
    });

    final first = await dio.get<Map<String, dynamic>>('/me');
    expect(first.data!['data'], 'fresh');
    expect(cache.entries['/me']!.etag, '"v1"');

    final second = await dio.get<Map<String, dynamic>>('/me');
    expect(second.statusCode, 200);
    expect(second.data!['data'], 'fresh');
    expect(second.extra[EtagInterceptor.fromCacheKey], isTrue);
    expect(adapter.requests.last.headers['If-None-Match'], '"v1"');
  });

  test('retries a 503 with backoff, then succeeds', () async {
    var calls = 0;
    await build(
      (o) async =>
          ++calls < 3 ? apiError(503, 'unavailable') : jsonBody({'data': 'ok'}),
    );

    final res = await dio.get<Map<String, dynamic>>('/me/performance');
    expect(res.data!['data'], 'ok');
    expect(calls, 3);
    expect(sleeps, hasLength(2));
    expect(
      sleeps[1],
      greaterThan(sleeps[0] - const Duration(milliseconds: 500)),
    );
  });

  test('waits for Retry-After on 429', () async {
    var calls = 0;
    await build(
      (o) async => ++calls == 1
          ? jsonBody(
              {
                'error': {'code': 'rate_limited', 'message': 'slow down'},
              },
              status: 429,
              headers: {'retry-after': '7'},
            )
          : jsonBody({'data': 'ok'}),
    );

    await dio.get<void>('/me');
    expect(sleeps, [const Duration(seconds: 7)]);
  });

  test(
    'retries a lost connection once, quickly, then reports offline',
    () async {
      await build(
        (o) async => throw DioException.connectionError(
          requestOptions: o,
          reason: 'offline',
        ),
      );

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
      expect(sleeps, [const Duration(milliseconds: 600)]);
    },
  );

  test('gives up after the retry limit and reports the outage', () async {
    await build(
      (o) async => apiError(503, 'unavailable', 'Down for maintenance'),
    );

    try {
      await dio.get<void>('/me');
      fail('should throw');
    } on DioException catch (e) {
      final f = ApiFailure.from(e);
      expect(f, isA<ServerUnavailableFailure>());
      expect(f.message, 'Down for maintenance');
    }
    expect(adapter.countPath('/me'), 3);
  });
}
