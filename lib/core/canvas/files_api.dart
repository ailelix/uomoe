// The private download client keeps the bare Dio out of the public surface,
// which `prefer_initializing_formals` cannot express.
// ignore_for_file: prefer_initializing_formals
import 'package:dio/dio.dart';

import '../auth/canvas/canvas_constants.dart';
import '../common/error_mapping.dart';
import '../common/errors.dart';
import '../common/paged.dart';
import '../storage/download_store.dart';
import '../storage/video_download_store.dart';
import 'canvas_http.dart';
import 'models/file.dart';
import 'models/json_helpers.dart';

/// A Canvas file resolved for streaming playback.
class CanvasFileVideo {
  const CanvasFileVideo({required this.title, required this.url});

  /// Display name without its file extension.
  final String title;

  /// Self-authenticating download URL (carries a `verifier`).
  final Uri url;
}

class FilesApi {
  FilesApi(this._http, this._downloads, {required Dio downloadDio})
    : _downloadDio = downloadDio;

  final CanvasHttp _http;
  final DownloadStore _downloads;

  /// Bare HTTP client used for self-authenticating (verifier) download URLs.
  ///
  /// Canvas redirects these to an inst-fs CDN URL. Sending the OAuth bearer
  /// token along would leak it to the CDN because redirects copy request
  /// headers, and the URL needs no token anyway.
  final Dio _downloadDio;

  Stream<CanvasFile> watchFile(
    int fileId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'files/$fileId',
      (json) => CanvasFile.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Stream<CanvasFolder> watchRootFolder(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'courses/$courseId/folders/root',
      (json) => CanvasFolder.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<CanvasFolder>> watchSubfolders(
    int folderId, {
    bool forceNetwork = false,
  }) {
    return _http.watchPage(
      'folders/$folderId/folders',
      CanvasFolder.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<CanvasFolder>> watchNextSubfolders(
    PageCursor cursor, {
    bool forceNetwork = false,
  }) {
    return _http.watchNextPage(
      cursor,
      CanvasFolder.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<CanvasFile>> watchFiles(
    int folderId, {
    bool forceNetwork = false,
  }) {
    return _http.watchPage(
      'folders/$folderId/files',
      CanvasFile.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<CanvasFile>> watchNextFiles(
    PageCursor cursor, {
    bool forceNetwork = false,
  }) {
    return _http.watchNextPage(
      cursor,
      CanvasFile.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Future<DownloadedFile> download(
    CanvasFile file, {
    void Function(int received, int total)? onProgress,
  }) async {
    final existing = await _downloads.find(file.id);
    if (existing != null &&
        (file.updatedAt == null ||
            !file.updatedAt!.isAfter(existing.downloadedAt))) {
      return existing;
    }
    final url = file.url;
    if (url == null) {
      throw const ServiceFailureException('File has no download URL');
    }

    try {
      return await _downloads.save(file.id, file.displayName, (target) async {
        await _http.dio.download(
          url.toString(),
          target.path,
          onReceiveProgress: onProgress,
        );
      });
    } on CoreException {
      rethrow;
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  /// Resolves a video/audio Canvas file (e.g. a `media_attachments_iframe`
  /// embed) into a playable URL.
  ///
  /// The returned `url` carries its own `verifier` and redirects to a signed
  /// inst-fs CDN URL that supports Range requests, so the player can stream it
  /// without Canvas auth headers. Throws [ServiceFailureException] when the
  /// file is locked for the current user or has no download URL.
  Future<CanvasFileVideo> resolveVideo(int fileId) async {
    final file = await _http.getNetworkOnly(
      'files/$fileId',
      (json) => CanvasFile.fromJson(asJsonMap(json)),
    );
    final url = file.url;
    if (file.lockedForUser) {
      throw const ServiceFailureException('File is locked');
    }
    if (url == null || !url.hasScheme) {
      throw const ServiceFailureException('File has no download URL');
    }
    return CanvasFileVideo(title: _stripExtension(file.displayName), url: url);
  }

  /// Resolves [fileId] via [resolveVideo] and saves the file into [store]
  /// under [canvasMediaDownloadKey].
  Future<DownloadedVideo> downloadVideo(
    VideoDownloadStore store,
    int fileId, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancel,
  }) async {
    final video = await resolveVideo(fileId);
    try {
      return await store.save(
        canvasMediaDownloadKey(fileId),
        video.title,
        (target) => _downloadDio.download(
          video.url.toString(),
          target.path,
          onReceiveProgress: onProgress,
          cancelToken: cancel,
        ),
      );
    } on CoreException {
      rethrow;
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) rethrow;
      throw unwrapCoreException(e);
    }
  }

  static String _stripExtension(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  Future<Uri?> previewUrl(int fileId) {
    return _http.getNetworkOnly(
      'files/$fileId',
      (json) {
        final map = asJsonMap(json);
        final uri = parseUri(map['preview_url']);
        if (uri == null) return null;
        return uri.hasScheme ? uri : Uri.https(canvasDomain).resolveUri(uri);
      },
      query: const {'include[]': 'enhanced_preview_url'},
    );
  }
}
