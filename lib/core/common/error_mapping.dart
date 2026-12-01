import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'errors.dart';
import 'service.dart';

/// Maps a [DioException] into one of the four [CoreException] subtypes.
CoreException mapDioException(DioException e, Service service) {
  final inner = e.error;
  if (inner is CoreException) return inner;

  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return const OfflineException();

    case DioExceptionType.badCertificate:
      return ServiceFailureException('TLS certificate error', cause: e);

    case DioExceptionType.cancel:
      return ServiceFailureException('Request cancelled', cause: e);

    case DioExceptionType.transformTimeout:
      return ServiceFailureException('Response transform timed out', cause: e);

    case DioExceptionType.badResponse:
      final response = e.response;
      final status = response?.statusCode ?? 0;
      if (status == 401) {
        return NeedsLoginException(service);
      }
      if (status >= 400 && status < 500) {
        return ServerRejectedException(status, _extractReason(response?.data));
      }
      return ServiceFailureException(
        'Upstream server error ($status)',
        cause: e,
      );

    case DioExceptionType.unknown:
      if (inner is SocketException || inner is HandshakeException) {
        return const OfflineException();
      }
      return ServiceFailureException(
        inner?.toString() ?? e.message ?? 'Unexpected service failure',
        cause: inner ?? e,
      );
  }
}

/// Unwraps a [CoreException] from a thrown error, wrapping anything else in
/// [ServiceFailureException].
CoreException unwrapCoreException(Object error) {
  if (error is CoreException) return error;
  if (error is DioException && error.error is CoreException) {
    return error.error! as CoreException;
  }
  if (error is SocketException) return const OfflineException();
  return ServiceFailureException(error.toString(), cause: error);
}

/// Dio interceptor placed last in the chain so all [DioException]s carry a
/// mapped [CoreException] in `error`.
class ErrorMappingInterceptor extends Interceptor {
  ErrorMappingInterceptor(this.service);

  final Service service;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final mapped = mapDioException(err, service);
    handler.next(err.copyWith(error: mapped));
  }
}

String? _extractReason(Object? data) {
  if (data == null) return null;

  Object? decoded = data;
  if (data is String) {
    final trimmed = data.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        return _clampReason(trimmed);
      }
    } else {
      return _clampReason(trimmed);
    }
  }

  if (decoded is Map) {
    final errors = decoded['errors'];
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      if (first is Map && first['message'] is String) {
        final msg = (first['message'] as String).trim();
        if (msg.isNotEmpty) return _clampReason(msg);
      } else if (first is String && first.trim().isNotEmpty) {
        return _clampReason(first.trim());
      }
    }
    for (final key in const [
      'message',
      'ExceptionMessage',
      'Message',
      'error_description',
      'error',
    ]) {
      final value = decoded[key];
      if (value is String && value.trim().isNotEmpty) {
        return _clampReason(value.trim());
      }
    }
  }

  return null;
}

String _clampReason(String value) =>
    value.length <= 300 ? value : value.substring(0, 300);
