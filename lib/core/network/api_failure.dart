import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Thrown when the session can no longer be refreshed: the driver must sign
/// in again to get fresh data. Cached data stays readable.
class SessionEndedException implements Exception {
  const SessionEndedException();
}

/// A reused keep-alive connection that the server or the mobile network had
/// already closed. Safe to retry at once on a new connection.
bool isDroppedConnection(DioException e) {
  final cause = e.error;
  if (cause is HttpException) {
    return true; // "Connection closed before full header was received"
  }
  if (cause is SocketException) {
    final msg = cause.message.toLowerCase();
    final os = cause.osError?.message.toLowerCase() ?? '';
    return msg.contains('closed') ||
        os.contains('reset') ||
        os.contains('broken pipe');
  }
  return false;
}

/// Every way a request can fail, in terms the UI can act on.
sealed class ApiFailure implements Exception {
  const ApiFailure(this.message);

  /// Safe to show to the driver.
  final String message;

  /// Whether pull-to-refresh is likely to help.
  bool get isTransient => true;

  static ApiFailure from(Object error) {
    if (error is ApiFailure) return error;
    if (error is SessionEndedException) return const SessionExpiredFailure();
    if (error is! DioException) {
      if (kDebugMode) debugPrint('[api] unexpected: $error');
      return UnexpectedFailure(error.toString());
    }
    if (kDebugMode) {
      // Method, path and cause only: never headers or bodies (tokens).
      final o = error.requestOptions;
      debugPrint(
        '[api] ${o.method} ${o.path} failed: ${error.type.name} '
        'status=${error.response?.statusCode} cause=${error.error}',
      );
    }
    if (error.error is SessionEndedException) {
      return const SessionExpiredFailure();
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const TimeoutFailure();
      case DioExceptionType.connectionError:
        if (isDroppedConnection(error)) return const ConnectionDroppedFailure();
        return const OfflineFailure();
      case DioExceptionType.badCertificate:
        return const UnexpectedFailure(
          'The server could not be verified. Check the date and time on this phone.',
        );
      case DioExceptionType.cancel:
        return const UnexpectedFailure('The request was cancelled.');
      case DioExceptionType.unknown:
        if (isDroppedConnection(error)) return const ConnectionDroppedFailure();
        if (error.error is SocketException) return const OfflineFailure();
        return UnexpectedFailure(error.message ?? 'Something went wrong.');
      case DioExceptionType.badResponse:
        break;
    }

    final response = error.response;
    final status = response?.statusCode ?? 0;
    final body = response?.data;
    String? code;
    String? apiMessage;
    if (body is Map && body['error'] is Map) {
      code = body['error']['code'] as String?;
      apiMessage = body['error']['message'] as String?; // "Safe to show."
    }

    switch (status) {
      case 401:
        if (code == 'invalid_credentials') {
          return InvalidCredentialsFailure(
            apiMessage ?? 'Wrong username or password.',
          );
        }
        return const SessionExpiredFailure();
      case 403:
        return ForbiddenFailure(
          apiMessage ?? 'This login cannot use the app at the moment.',
        );
      case 429:
        final retryAfter = int.tryParse(
          response?.headers.value('retry-after') ?? '',
        );
        return RateLimitedFailure(
          retryAfter == null ? null : Duration(seconds: retryAfter),
          apiMessage ?? 'Too many requests. Please wait a moment.',
        );
      case 503:
        return ServerUnavailableFailure(
          apiMessage ??
              'The service is down for now. Your saved data is still here.',
        );
      default:
        return RequestFailure(
          code,
          apiMessage ?? 'The server could not handle the request ($status).',
        );
    }
  }
}

class OfflineFailure extends ApiFailure {
  const OfflineFailure() : super('No connection. Showing your saved data.');
}

class ConnectionDroppedFailure extends ApiFailure {
  const ConnectionDroppedFailure()
    : super('The connection dropped. Please try again.');
}

class TimeoutFailure extends ApiFailure {
  const TimeoutFailure()
    : super('The network is slow. Showing your saved data.');
}

class ServerUnavailableFailure extends ApiFailure {
  const ServerUnavailableFailure(super.message);
}

class RateLimitedFailure extends ApiFailure {
  const RateLimitedFailure(this.retryAfter, String message) : super(message);
  final Duration? retryAfter;
}

class SessionExpiredFailure extends ApiFailure {
  const SessionExpiredFailure()
    : super('Your session has ended. Sign in again to update.');
  @override
  bool get isTransient => false;
}

class InvalidCredentialsFailure extends ApiFailure {
  const InvalidCredentialsFailure(super.message);
  @override
  bool get isTransient => false;
}

class ForbiddenFailure extends ApiFailure {
  const ForbiddenFailure(super.message);
  @override
  bool get isTransient => false;
}

class RequestFailure extends ApiFailure {
  const RequestFailure(this.code, String message) : super(message);
  final String? code;
  @override
  bool get isTransient => false;
}

class UnexpectedFailure extends ApiFailure {
  const UnexpectedFailure(super.message);
}
