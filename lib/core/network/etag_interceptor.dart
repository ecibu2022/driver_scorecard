import 'dart:convert';

import 'package:dio/dio.dart';

import 'response_cache.dart';

/// Sends `If-None-Match` on GETs and turns a 304 into the cached body, so an
/// unchanged screen costs a few hundred bytes instead of the full payload.
/// Every 200 is stored for offline use.
class EtagInterceptor extends Interceptor {
  EtagInterceptor(this._cache, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final ResponseCache _cache;
  final DateTime Function() _now;

  static const cacheKey = 'cache_key';
  static const fromCacheKey = 'from_cache';
  static const _skipEtagKey = 'skip_etag';

  /// The cache key for a request: its path and query, without the host.
  static String keyFor(RequestOptions options) =>
      options.extra[cacheKey] as String? ??
      Uri(
        path: options.path,
        queryParameters: _stringify(options.queryParameters),
      ).toString();

  static Map<String, String>? _stringify(Map<String, dynamic> q) =>
      q.isEmpty ? null : q.map((k, v) => MapEntry(k, '$v'));

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.method == 'GET' && options.extra[_skipEtagKey] != true) {
      final cached = await _cache.read(keyFor(options));
      if (cached?.etag != null) options.headers['If-None-Match'] = cached!.etag;
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    if (options.method != 'GET') {
      handler.next(response);
      return;
    }
    final key = keyFor(options);

    if (response.statusCode == 304) {
      final cached = await _cache.read(key);
      if (cached == null) {
        // The cache was cleared under us: ask again for the full body.
        options.extra[_skipEtagKey] = true;
        options.headers.remove('If-None-Match');
        try {
          final full = await Dio().fetch<dynamic>(options);
          if (full.statusCode == 200 && full.data != null) {
            await _cache.write(
              CachedResponse(
                key: key,
                body: jsonEncode(full.data),
                etag: full.headers.value('etag'),
                fetchedAt: _now(),
              ),
            );
          }
          handler.resolve(full);
        } on DioException catch (e) {
          handler.reject(e);
        }
        return;
      }
      await _cache.write(
        CachedResponse(
          key: key,
          body: cached.body,
          etag: cached.etag,
          fetchedAt: _now(), // confirmed fresh just now
        ),
      );
      response
        ..data = jsonDecode(cached.body)
        ..statusCode = 200
        ..extra[fromCacheKey] = true;
      handler.next(response);
      return;
    }

    if (response.statusCode == 200 && response.data != null) {
      await _cache.write(
        CachedResponse(
          key: key,
          body: jsonEncode(response.data),
          etag: response.headers.value('etag'),
          fetchedAt: _now(),
        ),
      );
    }
    handler.next(response);
  }
}
