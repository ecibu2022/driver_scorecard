/// A stored GET response: the body for offline use, the ETag for 304s.
class CachedResponse {
  const CachedResponse({
    required this.key,
    required this.body,
    required this.fetchedAt,
    this.etag,
  });

  final String key;
  final String body;
  final String? etag;
  final DateTime fetchedAt;
}

abstract interface class ResponseCache {
  Future<CachedResponse?> read(String key);
  Future<void> write(CachedResponse entry);
  Future<void> clear();
}

class MemoryResponseCache implements ResponseCache {
  final Map<String, CachedResponse> entries = {};

  @override
  Future<CachedResponse?> read(String key) async => entries[key];

  @override
  Future<void> write(CachedResponse entry) async => entries[entry.key] = entry;

  @override
  Future<void> clear() async => entries.clear();
}
