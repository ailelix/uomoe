import 'dart:convert';

import 'package:dio/dio.dart';

import '../auth/resource_booker/rb_config.dart';
import '../common/error_mapping.dart';
import '../common/errors.dart';

/// Uncached network-only HTTP wrapper for Resource Booker endpoints.
///
/// Every request carries `Origin`/`Referer` of the Resource Booker site:
/// Scientia resolves the institution from `Origin` even for Bearer-token
/// requests, and answers 500 (NullReferenceException) without it.
class RbHttp {
  RbHttp({required this._dio, required this._config});

  final Dio _dio;
  final Future<RbConfig> Function() _config;

  static const Map<String, String> _institutionHeaders = {
    'Origin': rbSiteOrigin,
    'Referer': '$rbSiteOrigin/',
  };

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
    Duration? receiveTimeout,
  }) async {
    try {
      final url = await _resolve(path, query);
      final resp = await _dio.get<String>(
        url.toString(),
        options: Options(
          responseType: ResponseType.plain,
          headers: _institutionHeaders,
          receiveTimeout: receiveTimeout,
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
          headers: _institutionHeaders,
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
          headers: _institutionHeaders,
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
