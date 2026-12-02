import 'dart:convert';
import 'dart:io' show Cookie, HttpHeaders;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import '../auth/canvas/canvas_constants.dart';
import '../canvas/models/json_helpers.dart';
import '../common/error_mapping.dart';
import '../common/errors.dart';
import '../common/service.dart';
import '../storage/video_download_store.dart';
import 'lti_form.dart';
import 'srt_to_vtt.dart';

/// Hostname serving University of Manchester Canvas Studio.
const studioHost = 'uom.instructuremedia.com';

/// Resolved playback details for a Canvas Studio video.
class StudioVideo {
  const StudioVideo({
    required this.title,
    this.duration,
    required this.streamUrl,
    this.expiresAt,
    this.captionsUrl,
    required this.locked,
  });

  final String title;
  final Duration? duration;
  final Uri streamUrl;
  final DateTime? expiresAt;
  final Uri? captionsUrl;
  final bool locked;
}

class _StudioCourseSession {
  const _StudioCourseSession({
    required this.ltiParams,
    required this.userId,
    required this.token,
    required this.lockSeekForward,
    required this.lockSpeed,
    required this.createdAt,
  });

  final String ltiParams;
  final String userId;
  final String token;
  final bool lockSeekForward;
  final bool lockSpeed;
  final DateTime createdAt;

  String get authHeader => 'Bearer user_id="$userId", token="$token"';
}

/// Resolves Canvas Studio embeds into direct mp4 stream URLs and WebVTT
/// captions via a course-scoped LTI 1.1 launch over plain HTTP.
class CanvasStudioApi {
  CanvasStudioApi({
    required this._launchUrl,
    required this._dio,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _sessionTtl = Duration(minutes: 55);
  static const _maxLaunchRedirects = 5;
  static final _bareLaunchToolUrl = Uri.https(studioHost, '/lti/launch');

  final Future<Uri> Function(int courseId, Uri toolUrl) _launchUrl;
  final Dio _dio;
  final DateTime Function() _clock;

  final Map<int, _StudioCourseSession> _sessions = {};
  final Map<int, Future<_StudioCourseSession>> _inFlightSessions = {};

  /// Clears all cached per-course Studio sessions (e.g. on Canvas sign-out).
  void clearSessions() {
    _sessions.clear();
    _inFlightSessions.clear();
  }

  /// Resolves [mediaId] inside [courseId] into a direct signed mp4 URL and
  /// metadata. Rebuilds the course LTI session once if Studio rejects it with
  /// 400 or 401.
  Future<StudioVideo> resolve(int courseId, String mediaId) async {
    final session = await _sessionFor(courseId);
    try {
      return await _resolveWithSession(session, mediaId);
    } on ServerRejectedException catch (e) {
      if (e.statusCode != 400 && e.statusCode != 401) rethrow;
      _sessions.remove(courseId);
      final refreshed = await _sessionFor(courseId, forceRefresh: true);
      return _resolveWithSession(refreshed, mediaId);
    }
  }

  /// Downloads SRT captions from [url] and converts them to WebVTT text.
  Future<String> captionsVtt(Uri url) async {
    final response = await _runMapped(
      () => _dio.getUri<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      ),
    );
    return srtToVtt(response.data ?? '');
  }

  /// Resolves [mediaId] inside [courseId] and saves its mp4 stream and
  /// optional WebVTT captions into [store]. Caption fetch errors do not fail
  /// the download.
  Future<DownloadedVideo> download(
    VideoDownloadStore store,
    int courseId,
    String mediaId, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancel,
  }) async {
    final video = await resolve(courseId, mediaId);
    String? captionsText;
    final captionsUrl = video.captionsUrl;
    if (captionsUrl != null) {
      try {
        captionsText = await captionsVtt(captionsUrl);
      } catch (_) {
        // Missing or failing captions should not block offline video download.
      }
    }

    return store.save(
      studioDownloadKey(courseId, mediaId),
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

  Future<_StudioCourseSession> _sessionFor(
    int courseId, {
    bool forceRefresh = false,
  }) {
    if (!forceRefresh) {
      final cached = _sessions[courseId];
      if (cached != null &&
          _clock().isBefore(cached.createdAt.add(_sessionTtl))) {
        return Future.value(cached);
      }
      _sessions.remove(courseId);
    } else {
      _sessions.remove(courseId);
    }

    return _inFlightSessions.putIfAbsent(courseId, () async {
      try {
        final session = await _buildSession(courseId);
        _sessions[courseId] = session;
        return session;
      } finally {
        _inFlightSessions.remove(courseId);
      }
    });
  }

  Future<_StudioCourseSession> _buildSession(int courseId) async {
    // Step 1 uses Canvas OAuth via _launchUrl; NeedsLoginException propagates.
    final oneTimeLaunchUrl = await _launchUrl(courseId, _bareLaunchToolUrl);

    // Step 2: GET one-time verifier URL using an ephemeral in-memory cookie jar
    // scoped strictly to canvas.manchester.ac.uk, following at most 5 redirects.
    final form = await _fetchLaunchForm(oneTimeLaunchUrl);

    // Step 3: POST form urlencoded without following redirects, extract lti_params.
    final launchResponse = await _runMapped(
      () => _dio.postUri<String>(
        form.action,
        data: form.fields,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.plain,
        ),
      ),
    );
    final launchStatus = launchResponse.statusCode ?? 0;
    final launchLocation = launchResponse.headers.value('location')?.trim();
    if (launchStatus < 300 ||
        launchStatus >= 400 ||
        launchLocation == null ||
        launchLocation.isEmpty) {
      throw ServiceFailureException(
        'Unexpected Studio LTI launch response ($launchStatus)',
      );
    }
    final redirectUri = Uri.tryParse(launchLocation);
    final ltiParams = redirectUri?.queryParameters['lti_params'];
    if (ltiParams == null || ltiParams.isEmpty) {
      throw const ServiceFailureException(
        'Missing lti_params in Studio LTI redirect',
      );
    }

    // Step 4: Exchange lti_params for Studio session token and embed flags.
    final paramsResponse = await _runMapped(
      () => _dio.get<String>(
        '/api/lti/launch_params',
        queryParameters: {'lti_params': ltiParams},
        options: Options(responseType: ResponseType.plain),
      ),
    );
    final paramsMap = _asJsonMapBody(
      paramsResponse.data,
      'Invalid Studio launch_params response',
    );
    final sessionMap = _nestedMap(
      paramsMap['session'],
      'Missing session in Studio launch_params',
    );
    final token = sessionMap['token'];
    final userMap = _nestedMap(
      sessionMap['user'],
      'Missing user in Studio launch_params',
    );
    final rawUserId = userMap['id'];
    final userId = rawUserId?.toString();
    if (token is! String ||
        token.isEmpty ||
        userId == null ||
        userId.isEmpty) {
      throw const ServiceFailureException(
        'Missing Studio session credentials in launch_params',
      );
    }

    return _StudioCourseSession(
      ltiParams: ltiParams,
      userId: userId,
      token: token,
      lockSeekForward: paramsMap['embed_lock_seek_forward'] == true,
      lockSpeed: paramsMap['embed_lock_speed'] == true,
      createdAt: _clock(),
    );
  }

  Future<LtiForm> _fetchLaunchForm(Uri initialUrl) async {
    if (initialUrl.host.toLowerCase() != canvasDomain) {
      throw const ServiceFailureException(
        'Unexpected host for Studio sessionless launch URL',
      );
    }

    final jar = CookieJar();
    var currentUri = initialUrl;

    for (var redirect = 0; redirect <= _maxLaunchRedirects; redirect++) {
      final cookies = await jar.loadForRequest(currentUri);
      final cookieHeader = cookies.isEmpty
          ? null
          : cookies.map((c) => '${c.name}=${c.value}').join('; ');

      final response = await _runMapped(
        () => _dio.getUri<String>(
          currentUri,
          options: Options(
            responseType: ResponseType.plain,
            headers: cookieHeader == null
                ? null
                : {HttpHeaders.cookieHeader: cookieHeader},
          ),
        ),
      );

      final rawSetCookies = response.headers[HttpHeaders.setCookieHeader];
      if (rawSetCookies != null && rawSetCookies.isNotEmpty) {
        final parsed = <Cookie>[];
        for (final raw in rawSetCookies) {
          try {
            parsed.add(Cookie.fromSetCookieValue(raw));
          } catch (_) {
            // Ignore malformed Set-Cookie header.
          }
        }
        if (parsed.isNotEmpty) {
          await jar.saveFromResponse(currentUri, parsed);
        }
      }

      final status = response.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        if (redirect == _maxLaunchRedirects) {
          throw const ServiceFailureException(
            'Too many redirects during Studio LTI launch',
          );
        }
        final rawLocation = response.headers
            .value(HttpHeaders.locationHeader)
            ?.trim();
        if (rawLocation == null || rawLocation.isEmpty) {
          throw const ServiceFailureException(
            'Missing redirect location during Studio LTI launch',
          );
        }
        final nextUri = currentUri.resolve(rawLocation);
        final scheme = nextUri.scheme.toLowerCase();
        if ((scheme != 'http' && scheme != 'https') ||
            nextUri.host.toLowerCase() != canvasDomain) {
          throw const ServiceFailureException(
            'Unexpected redirect host during Studio LTI launch',
          );
        }
        currentUri = nextUri;
        continue;
      }

      return parseLtiForm(response.data ?? '');
    }

    throw const ServiceFailureException(
      'Too many redirects during Studio LTI launch',
    );
  }

  Future<StudioVideo> _resolveWithSession(
    _StudioCourseSession session,
    String mediaId,
  ) async {
    final authHeaders = {'Authorization': session.authHeader};

    // Step 5: Resolve perspective_id for mediaId within this course launch.
    final perspectiveRefResponse = await _runMapped(
      () => _dio.get<String>(
        '/api/media_management/media/$mediaId/lti_perspective',
        queryParameters: {'lti_params': session.ltiParams},
        options: Options(
          headers: authHeaders,
          responseType: ResponseType.plain,
        ),
      ),
    );
    final perspectiveRefMap = _asJsonMapBody(
      perspectiveRefResponse.data,
      'Invalid Studio lti_perspective response',
    );
    final perspectiveId = perspectiveRefMap['perspective_id'];
    if (perspectiveId is! String || perspectiveId.isEmpty) {
      throw ServiceFailureException(
        'Missing perspective_id for Studio media $mediaId',
      );
    }

    // Step 6: Fetch perspective + media metadata.
    final perspectiveResponse = await _runMapped(
      () => _dio.get<String>(
        '/api/media_management/perspectives/$perspectiveId',
        options: Options(
          headers: authHeaders,
          responseType: ResponseType.plain,
        ),
      ),
    );
    final perspectiveBody = _asJsonMapBody(
      perspectiveResponse.data,
      'Invalid Studio perspective response',
    );
    final perspective = _nestedMap(
      perspectiveBody['perspective'],
      'Missing perspective object for Studio media $mediaId',
    );
    final media = _nestedMap(
      perspective['media'],
      'Missing media object for Studio media $mediaId',
    );

    final mediaTitle = (media['title'] as String?)?.trim();
    final perspectiveTitle = (perspective['title'] as String?)?.trim();
    final title = (mediaTitle != null && mediaTitle.isNotEmpty)
        ? mediaTitle
        : (perspectiveTitle ?? '');

    final rawDuration = parseDouble(media['duration']);
    final duration = rawDuration != null && rawDuration > 0
        ? Duration(milliseconds: (rawDuration * 1000).round())
        : null;

    final downloadUrl = _extractDownloadUrl(media['sources'], mediaId);
    final captionsUrl = _extractCaptionsUrl(media['captions']);

    // Step 7: Follow download_url 302 (without auto-redirect) to CloudFront mp4.
    final downloadResponse = await _runMapped(
      () => _dio.getUri<String>(
        downloadUrl,
        options: Options(responseType: ResponseType.plain),
      ),
    );
    final downloadStatus = downloadResponse.statusCode ?? 0;
    final streamLocation = downloadResponse.headers.value('location')?.trim();
    if (downloadStatus < 300 ||
        downloadStatus >= 400 ||
        streamLocation == null ||
        streamLocation.isEmpty) {
      throw ServiceFailureException(
        'Unexpected redirect response ($downloadStatus) for Studio media $mediaId',
      );
    }
    final streamUrl = Uri.tryParse(streamLocation);
    if (streamUrl == null || !streamUrl.hasScheme) {
      throw ServiceFailureException(
        'Invalid stream URL for Studio media $mediaId',
      );
    }

    return StudioVideo(
      title: title,
      duration: duration,
      streamUrl: streamUrl,
      expiresAt: _parseExpires(streamUrl),
      captionsUrl: captionsUrl,
      locked: session.lockSeekForward || session.lockSpeed,
    );
  }

  Uri _extractDownloadUrl(Object? rawSources, String mediaId) {
    if (rawSources is List) {
      for (final item in rawSources) {
        if (item is! Map) continue;
        final rawUrl = item['download_url'];
        if (rawUrl is String && rawUrl.isNotEmpty) {
          final parsed = Uri.tryParse(rawUrl);
          if (parsed != null && parsed.hasScheme) {
            return parsed;
          }
        }
      }
    }
    throw ServiceFailureException(
      'No download_url in Studio sources for media $mediaId',
    );
  }

  Uri? _extractCaptionsUrl(Object? rawCaptions) {
    if (rawCaptions is! List) return null;
    final baseUri = _studioBaseUri();
    for (final item in rawCaptions) {
      if (item is! Map) continue;
      if (item['status'] != 'published') continue;
      final rawUrl = item['url'];
      if (rawUrl is! String || rawUrl.isEmpty) continue;
      final parsed = Uri.tryParse(rawUrl);
      if (parsed == null) continue;
      return parsed.hasScheme ? parsed : baseUri.resolveUri(parsed);
    }
    return null;
  }

  Uri _studioBaseUri() {
    final configured = Uri.tryParse(_dio.options.baseUrl);
    if (configured != null && configured.hasScheme) {
      return configured;
    }
    return Uri.https(studioHost, '/');
  }

  static DateTime? _parseExpires(Uri streamUrl) {
    final expiresRaw = streamUrl.queryParameters['Expires'];
    final expiresSeconds = expiresRaw == null ? null : int.tryParse(expiresRaw);
    if (expiresSeconds == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      expiresSeconds * 1000,
      isUtc: true,
    );
  }

  static Map<String, Object?> _asJsonMapBody(
    Object? raw,
    String errorMessage,
  ) {
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      return asJsonMap(decoded);
    } on FormatException catch (e) {
      throw ServiceFailureException(errorMessage, cause: e);
    }
  }

  static Map<String, Object?> _nestedMap(Object? raw, String errorMessage) {
    try {
      return asJsonMap(raw);
    } on FormatException catch (e) {
      throw ServiceFailureException(errorMessage, cause: e);
    }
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
