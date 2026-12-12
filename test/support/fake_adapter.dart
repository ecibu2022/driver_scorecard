import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef Handler = Future<ResponseBody> Function(RequestOptions options);

/// An HttpClientAdapter that answers from a function and records requests.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  Handler handler;
  final List<RequestOptions> requests = [];

  int countPath(String path) => requests.where((r) => r.path == path).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(
  Object? body, {
  int status = 200,
  Map<String, String> headers = const {},
}) {
  return ResponseBody.fromString(
    body == null ? '' : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      for (final e in headers.entries) e.key: [e.value],
    },
  );
}

Map<String, dynamic> tokens(String access, String refresh) => {
  'access_token': access,
  'token_type': 'Bearer',
  'expires_in': 300,
  'refresh_token': refresh,
  'refresh_expires_in': 3600,
};

ResponseBody apiError(int status, String code, [String message = 'msg']) =>
    jsonBody({
      'error': {'code': code, 'message': message},
    }, status: status);
