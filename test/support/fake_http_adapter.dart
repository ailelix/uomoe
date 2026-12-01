import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class FakeResponse {
  const FakeResponse(
    this.status, {
    this.body = '',
    this.headers = const {'content-type': ['application/json']},
  }) : rawBytes = null;

  const FakeResponse.bytes(
    this.status,
    List<int> bytes, {
    this.headers = const {'content-type': ['application/octet-stream']},
  })  : rawBytes = bytes,
        body = '';

  final int status;
  final String body;
  final List<int>? rawBytes;
  final Map<String, List<String>> headers;
}

sealed class _QueuedItem {}

final class _QueuedResponse extends _QueuedItem {
  _QueuedResponse(this.response);
  final FakeResponse response;
}

final class _QueuedError extends _QueuedItem {
  _QueuedError(this.type, this.error);
  final DioExceptionType type;
  final Object? error;
}

/// FIFO scripted [HttpClientAdapter] for offline unit tests.
class FakeHttpAdapter implements HttpClientAdapter {
  final Queue<_QueuedItem> _queue = Queue();
  final List<RequestOptions> requests = [];
  final List<Uint8List> requestBodies = [];

  void enqueue(FakeResponse response) {
    _queue.add(_QueuedResponse(response));
  }

  void enqueueError(DioExceptionType type, {Object? error}) {
    _queue.add(_QueuedError(type, error));
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (requestStream != null) {
      final builder = BytesBuilder(copy: false);
      await for (final chunk in requestStream) {
        builder.add(chunk);
      }
      requestBodies.add(builder.takeBytes());
    } else {
      requestBodies.add(Uint8List(0));
    }

    if (_queue.isEmpty) {
      throw StateError(
        'FakeHttpAdapter queue is empty for ${options.method} ${options.uri}',
      );
    }

    final item = _queue.removeFirst();
    switch (item) {
      case _QueuedError(:final type, :final error):
        throw DioException(
          requestOptions: options,
          type: type,
          error: error,
        );
      case _QueuedResponse(:final response):
        final bytes = response.rawBytes ?? utf8.encode(response.body);
        return ResponseBody.fromBytes(
          bytes,
          response.status,
          headers: response.headers,
        );
    }
  }

  @override
  void close({bool force = false}) {}
}
