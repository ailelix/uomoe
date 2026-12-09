import 'dart:convert';

import 'package:dio/dio.dart';

import 'release_info.dart';

/// Client for fetching GitHub Release metadata and plain-text checksum files.
class GithubReleaseClient {
  GithubReleaseClient({required this._dio, required Uri repositoryUrl})
    : _apiBase = _buildApiBase(repositoryUrl);

  static const String _acceptHtmlJson = 'application/vnd.github.html+json';

  final Dio _dio;
  final Uri _apiBase;

  static Uri _buildApiBase(Uri repositoryUrl) {
    final segments = repositoryUrl.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (segments.length < 2) {
      throw ArgumentError.value(
        repositoryUrl,
        'repositoryUrl',
        'Expected a repository URL with owner and repo path segments.',
      );
    }
    final owner = segments[0];
    final repo = segments[1].endsWith('.git')
        ? segments[1].substring(0, segments[1].length - 4)
        : segments[1];
    return Uri.parse('https://api.github.com/repos/$owner/$repo');
  }

  Future<ReleaseInfo> fetchLatest() async {
    final uri = _apiBase.replace(path: '${_apiBase.path}/releases/latest');
    final response = await _dio.getUri<Object?>(
      uri,
      options: Options(headers: const {'Accept': _acceptHtmlJson}),
    );
    return ReleaseInfo.fromJson(_decodeMap(response.data));
  }

  Future<ReleaseInfo?> fetchByTag(String tag) async {
    final encodedTag = Uri.encodeComponent(tag);
    final uri = _apiBase.replace(
      path: '${_apiBase.path}/releases/tags/$encodedTag',
    );
    try {
      final response = await _dio.getUri<Object?>(
        uri,
        options: Options(headers: const {'Accept': _acceptHtmlJson}),
      );
      return ReleaseInfo.fromJson(_decodeMap(response.data));
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }

  Future<String> fetchText(Uri url) async {
    final response = await _dio.getUri<String>(
      url,
      options: Options(responseType: ResponseType.plain, followRedirects: true),
    );
    return response.data ?? '';
  }

  static Map<String, Object?> _decodeMap(Object? data) {
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } else if (data is Map) {
      return data.map((k, v) => MapEntry(k.toString(), v));
    }
    throw const FormatException('Expected a JSON object for GitHub release.');
  }
}
