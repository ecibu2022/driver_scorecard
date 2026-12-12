import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/etag_interceptor.dart';
import '../../../core/network/response_cache.dart';
import 'models.dart';

/// What the dashboard shows, and how fresh it is.
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.driver,
    required this.performance,
    required this.dataAsOf,
    required this.syncedAt,
  });

  final Driver driver;
  final Performance performance;

  /// When the business last updated the data (from the server).
  final DateTime? dataAsOf;

  /// When this phone last got it from the server.
  final DateTime syncedAt;

  /// The areas with records: the driver's own list, or failing that the
  /// areas the scorecard reports on.
  List<Area> get recordAreas => driver.areas.isNotEmpty
      ? driver.areas
      : [for (final a in performance.areas) a.area];
}

/// Cache first: [cached] reads instantly from disk, [refresh] asks the
/// server (sending ETags) and updates the cache.
class DashboardRepository {
  DashboardRepository({required this._dio, required this._cache});

  final Dio _dio;
  final ResponseCache _cache;

  static const _meKey = '/me';
  static String get _performanceKey => AppConfig.performancePath;

  Future<DashboardSnapshot?> cached() async {
    final me = await _cache.read(_meKey);
    final perf = await _cache.read(_performanceKey);
    if (me == null || perf == null) return null;
    try {
      return _build(
        jsonDecode(me.body) as Map<String, dynamic>,
        jsonDecode(perf.body) as Map<String, dynamic>,
        me.fetchedAt.isBefore(perf.fetchedAt) ? me.fetchedAt : perf.fetchedAt,
      );
    } on FormatException {
      return null; // a corrupt entry is not worth crashing over
    }
  }

  /// Throws [ApiFailure].
  Future<DashboardSnapshot> refresh() async {
    try {
      final results = await Future.wait([_get(_meKey), _get(_performanceKey)]);
      return _build(results[0], results[1], DateTime.now());
    } catch (e) {
      throw ApiFailure.from(e);
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final res = await _dio.get<Map<String, dynamic>>(
      path,
      options: Options(extra: {EtagInterceptor.cacheKey: path}),
    );
    return res.data ?? const {};
  }

  DashboardSnapshot _build(
    Map<String, dynamic> me,
    Map<String, dynamic> perf,
    DateTime syncedAt,
  ) {
    final driverJson = me['data'];
    final perfJson = perf['data'];
    return DashboardSnapshot(
      driver: Driver.fromJson(
        driverJson is Map<String, dynamic> ? driverJson : const {},
      ),
      performance: Performance.fromJson(
        perfJson is Map<String, dynamic> ? perfJson : const {},
      ),
      dataAsOf: dataAsOf(perf) ?? dataAsOf(me),
      syncedAt: syncedAt,
    );
  }
}
