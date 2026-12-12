import 'package:dio/dio.dart';

import '../auth/session_manager.dart';
import '../config/app_config.dart';
import 'auth_interceptor.dart';
import 'etag_interceptor.dart';
import 'pinned_roots.dart';
import 'response_cache.dart';
import 'retry_interceptor.dart';

class ApiClient {
  const ApiClient._();

  static BaseOptions baseOptions() => BaseOptions(
    baseUrl: AppConfig.baseUrl,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
    sendTimeout: AppConfig.connectTimeout,
    contentType: Headers.jsonContentType,
    responseType: ResponseType.json,
    // 304 Not Modified is a success: the EtagInterceptor fills in the body.
    validateStatus: (s) => s != null && ((s >= 200 && s < 300) || s == 304),
  );

  /// For sign-in, refresh and sign-out: no interceptors, so a refresh can
  /// never trigger another refresh.
  static Dio auth({HttpClientAdapter? adapter}) {
    final dio = Dio(baseOptions());
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
    } else {
      PinnedRoots.apply(dio); // only ISRG roots are trusted
    }
    return dio;
  }

  /// For data requests.
  static Dio data({
    required SessionManager session,
    required ResponseCache cache,
    HttpClientAdapter? adapter,
    RetryInterceptor? retry,
  }) {
    final dio = Dio(baseOptions());
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
    } else {
      PinnedRoots.apply(dio); // only ISRG roots are trusted
    }
    final auth = AuthInterceptor(session)..dio = dio;
    final retrier = (retry ?? RetryInterceptor())..dio = dio;
    dio.interceptors.addAll([auth, EtagInterceptor(cache), retrier]);
    return dio;
  }
}
