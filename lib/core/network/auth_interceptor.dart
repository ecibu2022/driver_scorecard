import 'package:dio/dio.dart';

import '../auth/session_manager.dart';
import 'api_failure.dart';

/// Adds the bearer token, refreshes it when it is about to expire, and on a
/// 401 refreshes once and replays the request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._session);

  final SessionManager _session;

  /// The Dio this interceptor is attached to, used to replay requests.
  late Dio dio;

  static const _retriedKey = 'auth_retried';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    var token = _session.usableAccessToken;
    if (token == null && _session.hasSession) {
      final result = await _session.refresh();
      if (result != RefreshResult.refreshed) {
        handler.reject(_failureFor(result, options));
        return;
      }
      token = _session.accessToken;
    }
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 || options.extra[_retriedKey] == true) {
      handler.next(err);
      return;
    }

    // Another request may already have refreshed while this one was in flight.
    final sent = options.headers['Authorization'];
    final current = _session.accessToken;
    if (current == null || sent == 'Bearer $current') {
      final result = await _session.refresh();
      if (result != RefreshResult.refreshed) {
        handler.next(_failureFor(result, options));
        return;
      }
    }

    options.extra[_retriedKey] = true;
    options.headers.remove('Authorization'); // onRequest sets the new one
    try {
      handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  DioException _failureFor(RefreshResult result, RequestOptions options) {
    if (result == RefreshResult.transientFailure) {
      // Report it as the network problem it is, so callers fall back to cache.
      final cause = _session.lastRefreshError;
      return DioException(
        requestOptions: options,
        type: cause?.type ?? DioExceptionType.connectionError,
        response: cause?.response,
        error: cause?.error,
      );
    }
    return DioException(
      requestOptions: options,
      type: DioExceptionType.unknown,
      error: const SessionEndedException(),
    );
  }
}
