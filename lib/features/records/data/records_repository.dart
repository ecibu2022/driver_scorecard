import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_failure.dart';
import '../../../core/network/etag_interceptor.dart';
import '../../../core/network/response_cache.dart';
import '../../dashboard/data/models.dart';
import 'record_item.dart';

/// Which records: one area, optionally limited to a date range.
class RecordsQuery extends Equatable {
  const RecordsQuery({required this.area, this.from, this.to});

  final Area area;

  /// Calendar dates (`YYYY-MM-DD`), both included.
  final String? from;
  final String? to;

  bool get isFiltered => from != null || to != null;

  @override
  List<Object?> get props => [area, from, to];
}

class RecordsResult {
  const RecordsResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.fetchedAt,
  });

  final List<RecordItem> items;
  final int page;
  final int pageSize;

  /// All records matching the query, when the server says.
  final int? total;

  /// When this phone got the page from the server.
  final DateTime fetchedAt;

  bool get hasMore => total != null
      ? page * pageSize < total!
      : items.length >= pageSize; // no total: a full page may have a next
}

/// Records are paged on the server, so the phone only ever holds the pages
/// the driver has scrolled to. Each page is cached on its own (path + query
/// is the cache key), so pages already seen stay readable offline.
class RecordsRepository {
  RecordsRepository({required this._dio, required this._cache});

  final Dio _dio;
  final ResponseCache _cache;

  /// 20 fills a phone screen about twice: small enough for a slow network,
  /// big enough that scrolling rarely waits. The API allows up to 50.
  static const pageSize = 20;

  static String _path(Area area) => '/me/${area.name}/records';

  static Map<String, dynamic> _params(RecordsQuery q, int page) => {
    'page': page,
    'pageSize': pageSize,
    'from': ?q.from,
    'to': ?q.to,
  };

  /// The same key the EtagInterceptor stores the response under.
  static String cacheKey(RecordsQuery q, int page) => EtagInterceptor.keyFor(
    RequestOptions(path: _path(q.area), queryParameters: _params(q, page)),
  );

  Future<RecordsResult?> cached(RecordsQuery q, int page) async {
    final entry = await _cache.read(cacheKey(q, page));
    if (entry == null) return null;
    try {
      return _parse(
        q.area,
        jsonDecode(entry.body) as Map<String, dynamic>,
        page,
        entry.fetchedAt,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Fetches page 1 of each area in the background, one at a time, so
  /// opening Records shows saved data at once, online or not. ETags make
  /// an unchanged page cost a few hundred bytes. Stops at the first sign the
  /// network or session is gone: no point hammering a dead connection.
  Future<void> prefetchFirstPages(Iterable<Area> areas) async {
    for (final area in areas) {
      if (area == Area.unknown) continue;
      try {
        await fetch(RecordsQuery(area: area), 1);
      } on ApiFailure catch (f) {
        if (f is OfflineFailure ||
            f is TimeoutFailure ||
            f is SessionExpiredFailure ||
            f is RateLimitedFailure) {
          return;
        }
      }
    }
  }

  /// Throws [ApiFailure].
  Future<RecordsResult> fetch(RecordsQuery q, int page) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        _path(q.area),
        queryParameters: _params(q, page),
      );
      return _parse(q.area, res.data ?? const {}, page, DateTime.now());
    } catch (e) {
      throw ApiFailure.from(e);
    }
  }

  RecordsResult _parse(
    Area area,
    Map<String, dynamic> body,
    int page,
    DateTime fetchedAt,
  ) {
    final meta = body['meta'] is Map<String, dynamic>
        ? body['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return RecordsResult(
      items: [
        for (final r in (body['data'] as List? ?? const []))
          if (r is Map<String, dynamic>) RecordItem.fromJson(area, r),
      ],
      page: (meta['page'] as num?)?.toInt() ?? page,
      pageSize: (meta['pageSize'] as num?)?.toInt() ?? pageSize,
      total: (meta['total'] as num?)?.toInt(),
      fetchedAt: fetchedAt,
    );
  }
}
