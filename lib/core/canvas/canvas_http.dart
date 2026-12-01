import 'dart:convert';

import 'package:dio/dio.dart';

import '../common/error_mapping.dart';
import '../common/errors.dart';
import '../common/link_header.dart';
import '../common/paged.dart';
import '../storage/canvas_cache.dart';

typedef JsonParser<T> = T Function(Object? json);

const canvasApiBaseUrl = 'https://canvas.manchester.ac.uk/api/v1/';

/// Cache-then-network HTTP layer for Canvas REST endpoints.
class CanvasHttp {
  CanvasHttp({
    required this._dio,
    required this.cache,
    required this.userId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    if (_dio.options.baseUrl.isEmpty) {
      _dio.options.baseUrl = canvasApiBaseUrl;
    }
  }

  final Dio _dio;
  final CanvasCache cache;
  final int? Function() userId;
  final DateTime Function() _clock;

  Dio get dio => _dio;

  Uri _resolveUri(String path, [Map<String, Object?>? query]) {
    final base = Uri.parse(_dio.options.baseUrl);
    final raw = Uri.parse(path);
    final resolved = raw.hasScheme ? raw : base.resolveUri(raw);
    if (query == null || query.isEmpty) return resolved;
    final merged = <String, dynamic>{
      ...resolved.queryParametersAll,
      for (final entry in query.entries)
        if (entry.value != null)
          entry.key: entry.value is Iterable
              ? (entry.value as Iterable).map((e) => '$e').toList()
              : '${entry.value}',
    };
    return resolved.replace(queryParameters: merged);
  }

  String? _cacheKey(Uri url) {
    final uid = userId();
    if (uid == null) return null;
    return '$uid|$url';
  }

  Stream<T> watch<T>(
    String path,
    JsonParser<T> parse, {
    Map<String, Object?>? query,
    bool forceNetwork = false,
  }) {
    final url = _resolveUri(path, query);
    return _watchEnvelope<T>(
      cacheUri: url,
      forceNetwork: forceNetwork,
      decodeCached: (raw) => parse(jsonDecode(raw)),
      fetchNetwork: () async {
        final resp = await _getRaw(url);
        final parsed = parse(_decodeJson(resp.data));
        return (rawToCache: resp.data ?? 'null', value: parsed);
      },
    );
  }

  Stream<List<T>> watchAll<T>(
    String path,
    T Function(Map<String, Object?>) parseItem, {
    Map<String, Object?>? query,
    bool forceNetwork = false,
  }) {
    final mergedQuery = <String, Object?>{'per_page': 100, ...?query};
    final firstUrl = _resolveUri(path, mergedQuery);
    return _watchEnvelope<List<T>>(
      cacheUri: firstUrl,
      forceNetwork: forceNetwork,
      decodeCached: (raw) => _parseJsonList(jsonDecode(raw), parseItem),
      fetchNetwork: () async {
        final combined = <Object?>[];
        Uri? nextUrl = firstUrl;
        while (nextUrl != null) {
          final resp = await _getRaw(nextUrl);
          final decoded = _decodeJson(resp.data);
          if (decoded is! List) {
            throw const ServiceFailureException(
              'Expected JSON array from Canvas list endpoint',
            );
          }
          combined.addAll(decoded);
          nextUrl = parseNextLink(resp.headers.value('link'));
        }
        final items = _parseJsonList(combined, parseItem);
        return (rawToCache: jsonEncode(combined), value: items);
      },
    );
  }

  Stream<Paged<T>> watchPage<T>(
    String path,
    T Function(Map<String, Object?>) parseItem, {
    Map<String, Object?>? query,
    bool forceNetwork = false,
  }) {
    final mergedQuery = <String, Object?>{'per_page': 30, ...?query};
    final url = _resolveUri(path, mergedQuery);
    return _watchPageUri(url, parseItem, forceNetwork: forceNetwork);
  }

  Stream<Paged<T>> watchNextPage<T>(
    PageCursor cursor,
    T Function(Map<String, Object?>) parseItem, {
    bool forceNetwork = false,
  }) {
    return _watchPageUri(cursor.url, parseItem, forceNetwork: forceNetwork);
  }

  Stream<Paged<T>> _watchPageUri<T>(
    Uri url,
    T Function(Map<String, Object?>) parseItem, {
    required bool forceNetwork,
  }) {
    return _watchEnvelope<Paged<T>>(
      cacheUri: url,
      forceNetwork: forceNetwork,
      decodeCached: (raw) {
        final envelope = jsonDecode(raw) as Map<String, Object?>;
        final items = _parseJsonList(envelope['items'], parseItem);
        final nextStr = envelope['next'] as String?;
        return Paged(
          items: items,
          next: nextStr == null ? null : PageCursor(Uri.parse(nextStr)),
        );
      },
      fetchNetwork: () async {
        final resp = await _getRaw(url);
        final decoded = _decodeJson(resp.data);
        final items = _parseJsonList(decoded, parseItem);
        final next = parseNextLink(resp.headers.value('link'));
        final page = Paged(
          items: items,
          next: next == null ? null : PageCursor(next),
        );
        final rawToCache = jsonEncode({
          'items': decoded,
          'next': next?.toString(),
        });
        return (rawToCache: rawToCache, value: page);
      },
    );
  }

  Future<T> getNetworkOnly<T>(
    String path,
    JsonParser<T> parse, {
    Map<String, Object?>? query,
  }) async {
    final url = _resolveUri(path, query);
    try {
      final resp = await _getRaw(url);
      return parse(_decodeJson(resp.data));
    } on CoreException {
      rethrow;
    } on FormatException catch (e) {
      throw ServiceFailureException('Malformed Canvas JSON response', cause: e);
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  Future<T> send<T>(
    String method,
    String path,
    JsonParser<T> parse, {
    Object? data,
    Map<String, Object?>? query,
    List<String> invalidates = const [],
    String? contentType,
  }) async {
    final url = _resolveUri(path, query);
    try {
      final resp = await _dio.request<String>(
        url.toString(),
        data: data,
        options: Options(
          method: method,
          responseType: ResponseType.plain,
          contentType: contentType,
        ),
      );
      if (invalidates.isNotEmpty) {
        await cache.invalidateWhere(
          (key) => invalidates.any(key.contains),
        );
      }
      final raw = resp.data;
      final decoded =
          (raw == null || raw.trim().isEmpty) ? null : _decodeJson(raw);
      return parse(decoded);
    } on CoreException {
      rethrow;
    } on FormatException catch (e) {
      throw ServiceFailureException('Malformed Canvas JSON response', cause: e);
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  Stream<T> _watchEnvelope<T>({
    required Uri cacheUri,
    required bool forceNetwork,
    required T Function(String raw) decodeCached,
    required Future<({String rawToCache, T value})> Function() fetchNetwork,
  }) async* {
    final key = _cacheKey(cacheUri);
    var emittedCache = false;

    if (!forceNetwork && key != null) {
      final entry = await cache.get(key);
      if (entry != null) {
        try {
          final cachedValue = decodeCached(entry.body);
          emittedCache = true;
          yield cachedValue;
          if (entry.isFresh(_clock(), freshFor: cache.freshFor)) {
            return;
          }
        } catch (_) {
          // Corrupt or incompatible cache entry: drop and fall back to network.
          await cache.invalidateWhere((k) => k == key);
        }
      }
    }

    try {
      final fetched = await fetchNetwork();
      if (key != null) {
        await cache.put(key, fetched.rawToCache);
      }
      yield fetched.value;
    } catch (e) {
      final coreErr = _toCoreException(e);
      if (coreErr is OfflineException && emittedCache) {
        return;
      }
      throw coreErr;
    }
  }

  Future<Response<String>> _getRaw(Uri url) {
    return _dio.get<String>(
      url.toString(),
      options: Options(responseType: ResponseType.plain),
    );
  }

  Object? _decodeJson(String? raw) {
    if (raw == null || raw.isEmpty) {
      throw const FormatException('Empty response body');
    }
    return jsonDecode(raw);
  }

  List<T> _parseJsonList<T>(
    Object? json,
    T Function(Map<String, Object?>) parseItem,
  ) {
    if (json is! List) {
      throw const ServiceFailureException('Expected JSON array from Canvas');
    }
    return [
      for (final item in json)
        parseItem((item as Map).cast<String, Object?>()),
    ];
  }

  CoreException _toCoreException(Object e) {
    if (e is FormatException) {
      return ServiceFailureException('Malformed Canvas response', cause: e);
    }
    if (e is TypeError) {
      return ServiceFailureException('Unexpected Canvas response shape', cause: e);
    }
    return unwrapCoreException(e);
  }
}
