import 'package:dio/dio.dart';

import '../common/error_mapping.dart';
import '../common/errors.dart';
import '../common/service.dart';
import '../storage/video_download_store.dart';
import 'embed_page_parser.dart';
import 'lecture_video_id.dart';
import 'lecture_video_models.dart';

/// Login-free client for `video.manchester.ac.uk` embed metadata and signed
/// lecture recording streams.
class LectureVideoApi {
  LectureVideoApi(this._dio);

  final Dio _dio;
  final Map<String, Future<LectureVideoInfo>> _infoCache = {};

  /// Fetches and caches embed metadata for [videoId]. Failed requests are not
  /// cached so callers can retry.
  Future<LectureVideoInfo> info(String videoId) {
    return _infoCache.putIfAbsent(videoId, () {
      return _fetchInfo(videoId).catchError((Object error, StackTrace stack) {
        _infoCache.remove(videoId);
        return Future<LectureVideoInfo>.error(error, stack);
      });
    });
  }

  /// Fetches fresh embed metadata and resolves `/weblounge-files/<videoId>`
  /// to its temporary signed stream URL.
  Future<LectureVideo> resolve(String videoId) async {
    final info = await _fetchInfo(videoId);
    final response = await _runMapped(
      () => _dio.get<String>(
        '/weblounge-files/$videoId',
        options: Options(responseType: ResponseType.plain),
      ),
    );
    final status = response.statusCode ?? 0;
    final location = response.headers.value('location')?.trim();
    if (status < 300 || status >= 400 || location == null || location.isEmpty) {
      throw ServiceFailureException(
        'Unexpected redirect response ($status) for lecture video $videoId',
      );
    }

    final streamUrl = Uri.tryParse(location);
    if (streamUrl == null || !streamUrl.hasScheme) {
      throw ServiceFailureException(
        'Invalid stream URL for lecture video $videoId',
      );
    }

    final expiresRaw = streamUrl.queryParameters['Expires'];
    final expiresSeconds = expiresRaw == null ? null : int.tryParse(expiresRaw);
    final expiresAt = expiresSeconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            expiresSeconds * 1000,
            isUtc: true,
          );

    return LectureVideo(
      videoId: info.videoId,
      title: info.title,
      addedAt: info.addedAt,
      captionsUrl: info.captionsUrl,
      streamUrl: streamUrl,
      expiresAt: expiresAt,
    );
  }

  /// Downloads WebVTT captions text from an absolute [url].
  Future<String> captions(Uri url) async {
    final response = await _runMapped(
      () => _dio.getUri<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      ),
    );
    return response.data ?? '';
  }

  /// Resolves [videoId] and saves its mp4 stream and optional WebVTT captions
  /// into [store]. Caption fetch errors do not fail the download.
  Future<DownloadedVideo> download(
    VideoDownloadStore store,
    String videoId, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancel,
  }) async {
    final video = await resolve(videoId);
    String? captionsText;
    final captionsUrl = video.captionsUrl;
    if (captionsUrl != null) {
      try {
        captionsText = await captions(captionsUrl);
      } catch (_) {
        // Missing or failing captions should not block offline video download.
      }
    }

    return store.save(
      lectureDownloadKey(videoId),
      video.title,
      (target) => _runMapped(
        () => _dio.download(
          video.streamUrl.toString(),
          target.path,
          onReceiveProgress: onProgress,
          cancelToken: cancel,
        ),
      ),
      captionsVtt: captionsText,
    );
  }

  /// Builds the unauthenticated preview thumbnail URL for [videoId].
  Uri thumbnailUrl(String videoId) => Uri.https(
        lectureVideoHost,
        '/weblounge-previews/$videoId',
        const {'style': 'videolist-preview'},
      );

  Future<LectureVideoInfo> _fetchInfo(String videoId) async {
    final response = await _runMapped(
      () => _dio.get<String>(
        '/embedded/$videoId',
        options: Options(responseType: ResponseType.plain),
      ),
    );
    return parseEmbedPage(response.data ?? '', videoId);
  }

  Future<T> _runMapped<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      final mapped = mapDioException(e, Service.canvas);
      if (mapped is NeedsLoginException) {
        throw const ServerRejectedException(401, null);
      }
      throw mapped;
    }
  }
}
