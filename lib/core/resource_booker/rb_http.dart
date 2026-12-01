import 'dart:convert';

import 'package:dio/dio.dart';

import '../auth/resource_booker/rb_config.dart';
import '../common/error_mapping.dart';
import '../common/errors.dart';

/// Uncached network-only HTTP wrapper for Resource Booker endpoints.
class RbHttp {
  RbHttp({required this._dio, required this._config});

  final Dio _dio;
  final Future<RbConfig> Function() _config;

  Future<Uri> _resolve(String path, [Map<String, Object?>? query]) async {
    final cfg = await _config();
    final base = cfg.apiBase;
    final resolved = base.resolve(path);
    if (query == null || query.isEmpty) return resolved;
    return resolved.replace(
      queryParameters: {
        ...resolved.queryParameters,
        for (final entry in query.entries)
          if (entry.value != null) entry.key: '${entry.value}',
      },
    );
  }

  Future<T> get<T>(
    String path,
    T Function(Object? json) parse, {
    Map<String, Object?>? query,
  }) async {
    try {
      final url = await _resolve(path, query);
      final resp = await _dio.get<String>(
        url.toString(),
        options: Options(responseType: ResponseType.plain),
      );
      return parse(_decodeNullable(resp.data));
    } on CoreException {
      rethrow;
    } on FormatException catch (e) {
      throw ServiceFailureException('Malformed Resource Booker JSON', cause: e);
    } on TypeError catch (e) {
      throw ServiceFailureException('Unexpected Resource Booker shape', cause: e);
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  Future<T> postJson<T>(
    String path,
    T Function(Object? json) parse, {
    Object? data,
    Map<String, Object?>? query,
  }) async {
    try {
      final url = await _resolve(path, query);
      final resp = await _dio.post<String>(
        url.toString(),
        data: data,
        options: Options(
          responseType: ResponseType.plain,
          contentType: Headers.jsonContentType,
        ),
      );
      return parse(_decodeNullable(resp.data));
    } on CoreException {
      rethrow;
    } on FormatException catch (e) {
      throw ServiceFailureException('Malformed Resource Booker JSON', cause: e);
    } on TypeError catch (e) {
      throw ServiceFailureException('Unexpected Resource Booker shape', cause: e);
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  Future<void> postForm(
    String path, {
    Map<String, String> fields = const {},
  }) async {
    try {
      final url = await _resolve(path);
      final body = fields.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
          )
          .join('&');
      await _dio.post<String>(
        url.toString(),
        data: body,
        options: Options(
          responseType: ResponseType.plain,
          contentType: Headers.formUrlEncodedContentType,
        ),
      );
    } on CoreException {
      rethrow;
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  Object? _decodeNullable(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return jsonDecode(raw);
  }
}
