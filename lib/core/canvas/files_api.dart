import '../common/error_mapping.dart';
import '../common/errors.dart';
import '../common/paged.dart';
import '../storage/download_store.dart';
import 'canvas_http.dart';
import 'models/file.dart';
import 'models/json_helpers.dart';

class FilesApi {
  FilesApi(this._http, this._downloads);

  final CanvasHttp _http;
  final DownloadStore _downloads;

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
}
