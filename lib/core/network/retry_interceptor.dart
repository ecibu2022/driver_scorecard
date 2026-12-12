import 'dart:math';

import 'package:dio/dio.dart';

import 'api_failure.dart';

/// Retries GETs that failed for a reason that may pass: timeouts, 503, and
/// 429 (after the server's `Retry-After`). Writes are never retried, and a
/// plain "no connection" fails fast so the app can show cached data at once.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    this.maxRetries = 2,
    this.baseDelay = const Duration(seconds: 1),
    this.maxRetryAfter = const Duration(seconds: 30),
    Future<void> Function(Duration)? sleep,
    Random? random,
  }) : _sleep = sleep ?? Future<void>.delayed,
       _random = random ?? Random();

  final int maxRetries;
  final Duration baseDelay;
  final Duration maxRetryAfter;
  final Future<void> Function(Duration) _sleep;
  final Random _random;

  late Dio dio;

  static const _attemptKey = 'retry_attempt';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = options.extra[_attemptKey] as int? ?? 0;
    final delay = _delayFor(err, attempt);
    if (options.method != 'GET' || attempt >= maxRetries || delay == null) {
      handler.next(err);
      return;
    }
    await _sleep(delay);
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Duration? _delayFor(DioException err, int attempt) {
    // A stale keep-alive socket: try once more straight away.
    if (isDroppedConnection(err)) return attempt == 0 ? Duration.zero : null;
    // The first call after the app opens often fails while the radio or
    // DNS wakes up: one short retry before calling it offline.
    if (err.type == DioExceptionType.connectionError) {
      return attempt == 0 ? const Duration(milliseconds: 600) : null;
    }
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
        return _backoff(attempt);
      case DioExceptionType.badResponse:
        final status = err.response?.statusCode;
        if (status == 503) return _backoff(attempt);
        if (status == 429) {
          final seconds = int.tryParse(
            err.response?.headers.value('retry-after') ?? '',
          );
          if (seconds == null) return _backoff(attempt);
          final wait = Duration(seconds: seconds);
          return wait > maxRetryAfter ? null : wait;
        }
        return null;
      default:
        return null;
    }
  }

  /// Exponential backoff with jitter, so many phones do not retry in step.
  Duration _backoff(int attempt) {
    final exp = baseDelay * pow(2, attempt).toInt();
    final jitter = Duration(milliseconds: _random.nextInt(500));
    return exp + jitter;
  }
}
