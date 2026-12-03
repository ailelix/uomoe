import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'video_source.dart';

/// Lists all locally downloaded videos from [VideoDownloadStore].
final downloadedVideosProvider = FutureProvider<List<DownloadedVideo>>((ref) {
  return ref.watch(videoDownloadStoreProvider).list();
});

/// App-level coordinator for active offline video downloads, keyed by
/// [VideoSource.downloadKey] with progress in `0.0..1.0`.
class VideoDownloadsNotifier extends Notifier<Map<String, double>> {
  final Map<String, CancelToken> _cancelTokens = {};

  @override
  Map<String, double> build() => const <String, double>{};

  /// Starts downloading [source] into [VideoDownloadStore]. Swallows
  /// cancellation ([DioExceptionType.cancel]); rethrows other failures so the
  /// caller can surface an error.
  Future<void> start(VideoSource source, String title) async {
    final key = source.downloadKey;
    if (state.containsKey(key)) return;

    final token = CancelToken();
    _cancelTokens[key] = token;
    state = {...state, key: 0.0};

    void onProgress(int received, int total) {
      if (token.isCancelled || !state.containsKey(key)) return;
      final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
      final prev = state[key] ?? 0.0;
      if ((progress - prev).abs() >= 0.01 || progress == 1.0) {
        state = {...state, key: progress.toDouble()};
      }
    }

    try {
      final store = ref.read(videoDownloadStoreProvider);
      switch (source) {
        case LectureSource(:final videoId):
          await ref.read(lectureVideoApiProvider).download(
            store,
            videoId,
            onProgress: onProgress,
            cancel: token,
          );
        case StudioSource(:final courseId, :final mediaId):
          await ref.read(canvasStudioApiProvider).download(
            store,
            courseId,
            mediaId,
            onProgress: onProgress,
            cancel: token,
          );
        case CanvasMediaSource(:final fileId):
          await ref.read(canvasClientProvider).files.downloadVideo(
            store,
            fileId,
            onProgress: onProgress,
            cancel: token,
          );
      }
    } catch (e) {
      if (!_isCancellation(e, token)) {
        rethrow;
      }
    } finally {
      _cancelTokens.remove(key);
      if (state.containsKey(key)) {
        final next = Map<String, double>.of(state)..remove(key);
        state = Map<String, double>.unmodifiable(next);
      }
      ref.invalidate(downloadedVideosProvider);
    }
  }

  /// Cancels an active download for [key], if any.
  void cancel(String key) {
    final token = _cancelTokens.remove(key);
    token?.cancel();
    if (state.containsKey(key)) {
      final next = Map<String, double>.of(state)..remove(key);
      state = Map<String, double>.unmodifiable(next);
    }
  }

  static bool _isCancellation(Object error, CancelToken token) {
    if (token.isCancelled) return true;
    if (error is DioException && error.type == DioExceptionType.cancel) {
      return true;
    }
    if (error is ServiceFailureException) {
      final cause = error.cause;
      if (cause is DioException && cause.type == DioExceptionType.cancel) {
        return true;
      }
    }
    return false;
  }
}

/// Active video download progresses mapped by [VideoSource.downloadKey].
final videoDownloadsProvider =
    NotifierProvider<VideoDownloadsNotifier, Map<String, double>>(
      VideoDownloadsNotifier.new,
    );
