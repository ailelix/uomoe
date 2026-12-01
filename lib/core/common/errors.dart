import 'service.dart';

/// Base error type for all failures crossing the `core` boundary.
sealed class CoreException implements Exception {
  const CoreException();

  String get message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The Service's Session is missing or expired and Silent Refresh failed.
final class NeedsLoginException extends CoreException {
  const NeedsLoginException(this.service, {this.detail});

  final Service service;

  /// Non-secret diagnostic reason (e.g. an OAuth error code), if known.
  final String? detail;

  @override
  String get message => detail == null
      ? 'Interactive login required for ${service.name}'
      : 'Interactive login required for ${service.name}: $detail';
}

/// The device could not reach the upstream server.
final class OfflineException extends CoreException {
  const OfflineException();

  @override
  String get message => 'No network connection';
}

/// The server rejected the request with a 4xx business/validation error.
final class ServerRejectedException extends CoreException {
  const ServerRejectedException(this.statusCode, this.reason);

  final int statusCode;
  final String? reason;

  @override
  String get message => reason ?? 'Request rejected ($statusCode)';
}

/// Upstream 5xx error or unexpected response shape.
final class ServiceFailureException extends CoreException {
  const ServiceFailureException(this.message, {this.cause});

  @override
  final String message;

  final Object? cause;
}
