import 'dart:io';

import 'package:dio/dio.dart';
import 'package:driver_scorecard/core/auth/secure_vault.dart';
import 'package:driver_scorecard/core/auth/session_manager.dart';
import 'package:driver_scorecard/core/network/api_client.dart';
import 'package:driver_scorecard/core/network/api_failure.dart';
import 'package:driver_scorecard/core/network/response_cache.dart';
import 'package:driver_scorecard/core/network/retry_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_adapter.dart';

DioException dropped(RequestOptions o) => DioException(
  requestOptions: o,
  type: DioExceptionType.unknown,
  error: const HttpException(
    'Connection closed before full header was received',
  ),
);

void main() {
  test('sign out, then sign in over a dropped connection, succeeds', () async {
    var loginCalls = 0;
    var dropNextLogin = false;
    final adapter = FakeAdapter((o) async {
      switch (o.path) {
        case '/auth/login':
          loginCalls++;
          if (dropNextLogin) {
            dropNextLogin = false;
            throw dropped(o);
          }
          return jsonBody(tokens('A$loginCalls', 'R$loginCalls'));
        case '/auth/logout':
          return jsonBody(null, status: 204);
        default:
          return jsonBody({'data': {}});
      }
    });
    final session = SessionManager(
      authDio: ApiClient.auth(adapter: adapter),
      vault: MemoryVault(),
    );

    await session.signIn(username: 'u', password: 'p');
    await session.signOut();
    expect(session.hasSession, isFalse);
    expect(
      adapter.requests.last.persistentConnection,
      isFalse,
      reason: 'logout must not leave a socket for the next login to reuse',
    );

    dropNextLogin = true;
    await session.signIn(username: 'u', password: 'p');
    expect(session.hasSession, isTrue);
    expect(session.accessToken, 'A3');
  });

  test(
    'a GET over a dropped connection is retried once, immediately',
    () async {
      var calls = 0;
      final sleeps = <Duration>[];
      final adapter = FakeAdapter((o) async {
        if (o.path == '/auth/login') return jsonBody(tokens('A1', 'R1'));
        if (++calls == 1) throw dropped(o);
        return jsonBody({'data': 'ok'});
      });
      final session = SessionManager(
        authDio: ApiClient.auth(adapter: adapter),
        vault: MemoryVault(),
      );
      await session.signIn(username: 'u', password: 'p');
      final dio = ApiClient.data(
        session: session,
        cache: MemoryResponseCache(),
        adapter: adapter,
        retry: RetryInterceptor(sleep: (d) async => sleeps.add(d)),
      );

      final res = await dio.get<Map<String, dynamic>>('/me');
      expect(res.data!['data'], 'ok');
      expect(sleeps, [Duration.zero]);
    },
  );

  test('a dropped connection is not reported as being offline', () {
    final f = ApiFailure.from(dropped(RequestOptions(path: '/me')));
    expect(f, isA<ConnectionDroppedFailure>());
    final offline = ApiFailure.from(
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/me'),
        reason: 'no route',
        error: const SocketException('Failed host lookup'),
      ),
    );
    expect(offline, isA<OfflineFailure>());
  });
}
