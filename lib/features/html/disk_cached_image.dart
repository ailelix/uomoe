import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// [ImageProvider] backed by a per-account disk cache.
///
/// Canvas images are protected by an `Authorization` header, so the cache key
/// is `account|url`: the same URL for another student maps to another file.
/// The provider also keeps a disk copy, so images survive restarts and work
/// offline once fetched.
@immutable
class DiskCachedNetworkImage extends ImageProvider<DiskCachedNetworkImage> {
  const DiskCachedNetworkImage({
    required this.cache,
    required this.account,
    required this.url,
    this.headers,
  });

  final ImageCacheStore cache;
  final String account;
  final String url;
  final Map<String, String>? headers;

  /// Downloaded bytes shared by concurrent widgets asking for the same image.
  static final Map<String, Future<Uint8List>> _downloads = {};
  static final Dio _dio = Dio(
    BaseOptions(followRedirects: true, responseType: ResponseType.bytes),
  );

  @override
  Future<DiskCachedNetworkImage> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<DiskCachedNetworkImage>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    DiskCachedNetworkImage key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(decode),
      scale: 1.0,
      debugLabel: url,
    );
  }

  Future<ui.Codec> _loadAsync(ImageDecoderCallback decode) async {
    final cached = await cache.find(account, url);
    if (cached != null) {
      try {
        return await _decodeFile(cached, decode);
      } catch (_) {
        try {
          await cached.delete();
        } on FileSystemException {
          // Corrupt entry: ignore, the download below repopulates it.
        }
      }
    }

    final generation = cache.generation;
    final bytes = await _download();
    if (bytes.isEmpty) {
      throw StateError('Empty image response for $url');
    }
    try {
      final file = await cache.save(
        account,
        url,
        bytes,
        generation: generation,
      );
      return await _decodeFile(file, decode);
    } on FileSystemException {
      // Disk full or read-only: still render the bytes we already have.
      return _decodeBytes(bytes, decode);
    } on StateError {
      // The cache was cleared (sign-out) while downloading; never persist the
      // previous account's protected image.
      return _decodeBytes(bytes, decode);
    }
  }

  /// Fetches [url], following redirects manually so the Canvas token is
  /// dropped as soon as the redirect leaves the Canvas host (inst-fs CDN
  /// URLs are signed and need no token).
  Future<List<int>?> _fetch(String url, Map<String, String>? headers) async {
    var current = Uri.parse(url);
    var requestHeaders = headers;
    for (var hop = 0; hop < 5; hop++) {
      final response = await _dio.get<List<int>>(
        current.toString(),
        options: Options(
          headers: requestHeaders,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 300 || status >= 400) return response.data;

      final location = response.headers.value('location');
      if (location == null) return response.data;
      current = current.resolve(location);
      if (requestHeaders != null &&
          current.host.toLowerCase() != Uri.parse(url).host.toLowerCase()) {
        requestHeaders = null;
      }
    }
    throw StateError('Too many redirects for $url');
  }

  Future<Uint8List> _download() {
    final key = '$account|$url';
    return _downloads.putIfAbsent(key, () async {
      try {
        final data = await _fetch(url, headers);
        return data == null ? Uint8List(0) : Uint8List.fromList(data);
      } finally {
        _downloads.remove(key);
      }
    });
  }

  Future<ui.Codec> _decodeFile(File file, ImageDecoderCallback decode) async {
    return _decodeBytes(await file.readAsBytes(), decode);
  }

  Future<ui.Codec> _decodeBytes(
    Uint8List bytes,
    ImageDecoderCallback decode,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DiskCachedNetworkImage &&
          other.account == account &&
          other.url == url);

  @override
  int get hashCode => Object.hash(account, url);

  @override
  String toString() => 'DiskCachedNetworkImage($account, $url)';
}
