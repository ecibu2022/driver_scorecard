import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../network/api_failure.dart';
import 'secure_vault.dart';

enum RefreshResult {
  /// A new token pair is in place.
  refreshed,

  /// The network or server failed. The session may still be fine.
  transientFailure,

  /// The refresh token was rejected. The driver must sign in again.
  sessionEnded,
}

enum SessionEvent { signedIn, ended, signedOut }

/// Owns the tokens.
///
/// * The access token lives in memory only.
/// * The refresh token and the session's end time live in the Keystore.
/// * Refresh tokens rotate and a reused one ends the session, so only one
///   refresh is ever in flight: concurrent callers share its result.
class SessionManager {
  SessionManager({
    required this._authDio,
    required this._vault,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  static const _kRefreshToken = 'refresh_token';
  static const _kSessionEndsAt = 'session_ends_at';

  final Dio _authDio;
  final SecureVault _vault;
  final DateTime Function() _now;
  final _events = StreamController<SessionEvent>.broadcast();

  String? _accessToken;
  DateTime? _accessExpiresAt;
  String? _refreshToken;
  DateTime? _sessionEndsAt;
  Completer<RefreshResult>? _inFlight;

  /// The error behind the last [RefreshResult.transientFailure].
  DioException? lastRefreshError;

  Stream<SessionEvent> get events => _events.stream;

  String? get accessToken => _accessToken;

  /// True when a refresh token is stored. The session may still have ended
  /// on the server; the first refresh will tell.
  bool get hasSession => _refreshToken != null;

  bool get sessionExpired {
    final ends = _sessionEndsAt;
    return ends != null && !_now().isBefore(ends);
  }

  /// The access token, unless it has expired or is about to.
  String? get usableAccessToken {
    final token = _accessToken, expires = _accessExpiresAt;
    if (token == null || expires == null) return null;
    final cutoff = expires.subtract(AppConfig.accessTokenLeeway);
    return _now().isBefore(cutoff) ? token : null;
  }

  Future<void> restore() async {
    // Both Keystore reads at once: each one is a slow platform call.
    final [refresh, ends] = await Future.wait([
      _vault.read(_kRefreshToken),
      _vault.read(_kSessionEndsAt),
    ]);
    _refreshToken = refresh;
    _sessionEndsAt = ends == null ? null : DateTime.tryParse(ends);
  }

  /// Throws [ApiFailure] on failure.
  Future<void> signIn({
    required String username,
    required String password,
  }) async {
    Future<Response<Map<String, dynamic>>> attempt() =>
        _authDio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {'username': username, 'password': password},
        );
    try {
      Response<Map<String, dynamic>> res;
      try {
        res = await attempt();
      } on DioException catch (e) {
        // The phone network often drops idle connections silently, e.g. while
        // the driver types their password after signing out. Repeating a
        // login is harmless, so try once more on a fresh connection.
        if (!isDroppedConnection(e)) rethrow;
        res = await attempt();
      }
      await _store(res.data!);
      _events.add(SessionEvent.signedIn);
    } catch (e) {
      throw ApiFailure.from(e);
    }
  }

  /// Swap the refresh token for a new pair, once, however many callers ask.
  Future<RefreshResult> refresh() {
    final running = _inFlight;
    if (running != null) return running.future;

    final completer = Completer<RefreshResult>();
    _inFlight = completer;
    _doRefresh()
        .then(
          completer.complete,
          onError: (Object _) {
            completer.complete(RefreshResult.transientFailure);
          },
        )
        .whenComplete(() => _inFlight = null);
    return completer.future;
  }

  Future<RefreshResult> _doRefresh() async {
    // Read the token from the Keystore, not memory: the background refresh
    // (BackgroundRefresh) may have rotated it since, and the old one is spent.
    final token = await _vault.read(_kRefreshToken);
    _refreshToken = token;
    if (token == null || sessionExpired) {
      await _end();
      return RefreshResult.sessionEnded;
    }
    try {
      final res = await _authDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': token},
      );
      await _store(res.data!);
      return RefreshResult.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 401) {
        // Invalid, expired or reused: this session is over.
        await _end();
        return RefreshResult.sessionEnded;
      }
      // No answer, 429 or 503. If the request reached the server before the
      // connection dropped, the token may already be used up; the next
      // refresh will then end the session and the driver signs in again.
      lastRefreshError = e;
      return RefreshResult.transientFailure;
    }
  }

  /// Ends the session on the server (best effort) and forgets every token.
  Future<void> signOut() async {
    final token = _accessToken;
    if (token != null) {
      try {
        await _authDio.post<void>(
          '/auth/logout',
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
            // Do not leave this socket open for the next sign-in to reuse.
            persistentConnection: false,
          ),
        );
      } catch (_) {
        // Offline or already expired: still sign out locally.
      }
    }
    await _clear();
    _events.add(SessionEvent.signedOut);
  }

  Future<void> _store(Map<String, dynamic> tokens) async {
    final access = tokens['access_token'] as String?;
    final refresh = tokens['refresh_token'] as String?;
    if (access == null || refresh == null) {
      throw const UnexpectedFailure('The server sent an incomplete sign-in.');
    }
    final now = _now();
    final expiresIn = (tokens['expires_in'] as num?)?.toInt() ?? 300;
    final sessionLeft = (tokens['refresh_expires_in'] as num?)?.toInt();
    final sessionEndsAt = sessionLeft == null
        ? _sessionEndsAt
        : now.add(Duration(seconds: sessionLeft));

    // Persist the new refresh token before using it: the old one is now spent.
    await _vault.write(_kRefreshToken, refresh);
    if (sessionEndsAt != null) {
      await _vault.write(_kSessionEndsAt, sessionEndsAt.toIso8601String());
    }
    _refreshToken = refresh;
    _sessionEndsAt = sessionEndsAt;
    _accessToken = access;
    _accessExpiresAt = now.add(Duration(seconds: expiresIn));
  }

  Future<void> _end() async {
    final hadSession = _refreshToken != null;
    await _clear();
    if (hadSession) _events.add(SessionEvent.ended);
  }

  Future<void> _clear() async {
    _accessToken = null;
    _accessExpiresAt = null;
    _refreshToken = null;
    _sessionEndsAt = null;
    // Only the session's own entries: the Keystore also holds the key that
    // encrypts the on-device cache (DatabaseKey).
    await _vault.delete(_kRefreshToken);
    await _vault.delete(_kSessionEndsAt);
  }

  Future<void> dispose() => _events.close();
}
