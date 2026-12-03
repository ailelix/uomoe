import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Provides the initialized [UomoeCore] instance.
///
/// Must be overridden in `ProviderScope` in `main.dart`.
final uomoeCoreProvider = Provider<UomoeCore>(
  (ref) => throw UnimplementedError(
    'uomoeCoreProvider must be overridden before use.',
  ),
);

/// Provides [CanvasAuth] from [uomoeCoreProvider].
final canvasAuthProvider = Provider<CanvasAuth>(
  (ref) => ref.watch(uomoeCoreProvider).canvasAuth,
);

/// Provides [CanvasClient] from [uomoeCoreProvider].
final canvasClientProvider = Provider<CanvasClient>(
  (ref) => ref.watch(uomoeCoreProvider).canvas,
);

/// Provides [RbAuth] from [uomoeCoreProvider].
final rbAuthProvider = Provider<RbAuth>(
  (ref) => ref.watch(uomoeCoreProvider).resourceBookerAuth,
);

/// Provides [RbClient] from [uomoeCoreProvider].
final rbClientProvider = Provider<RbClient>(
  (ref) => ref.watch(uomoeCoreProvider).resourceBooker,
);

/// Provides [DownloadStore] from [uomoeCoreProvider].
final downloadStoreProvider = Provider<DownloadStore>(
  (ref) => ref.watch(uomoeCoreProvider).downloads,
);

/// Provides [VideoDownloadStore] from [uomoeCoreProvider].
final videoDownloadStoreProvider = Provider<VideoDownloadStore>(
  (ref) => ref.watch(uomoeCoreProvider).videoDownloads,
);

/// Provides the per-account disk cache for images rendered in Canvas HTML.
final imageCacheStoreProvider = Provider<ImageCacheStore>(
  (ref) => ref.watch(uomoeCoreProvider).imageCache,
);

/// Partition key for the HTML image disk/memory cache.
///
/// Canvas images are authorised with the signed-in student's token, so cached
/// files must never cross accounts. The session stream rebuilds this provider
/// after sign-in/sign-out.
final canvasImageAccountProvider = Provider<String>((ref) {
  ref.watch(canvasSessionProvider);
  final userId = ref.read(canvasAuthProvider).userId;
  return userId == null ? 'anonymous' : 'user-$userId';
});

/// Provides [LectureVideoApi] from [uomoeCoreProvider].
final lectureVideoApiProvider = Provider<LectureVideoApi>(
  (ref) => ref.watch(uomoeCoreProvider).lectureVideos,
);

/// Provides [CanvasStudioApi] from [uomoeCoreProvider].
final canvasStudioApiProvider = Provider<CanvasStudioApi>(
  (ref) => ref.watch(uomoeCoreProvider).studio,
);

/// Stream of Canvas [SessionState], seeded immediately with the current state
/// before forwarding subsequent transitions from `canvasAuth.states`.
final canvasSessionProvider = StreamProvider<SessionState>((ref) {
  final auth = ref.watch(canvasAuthProvider);
  final controller = StreamController<SessionState>();
  controller.add(auth.state);
  final subscription = auth.states.listen(
    controller.add,
    onError: controller.addError,
    onDone: controller.close,
  );
  ref.onDispose(() {
    subscription.cancel();
    controller.close();
  });
  return controller.stream;
});

/// Stream of Resource Booker [SessionState], seeded with the current state.
final rbSessionProvider = StreamProvider<SessionState>((ref) {
  final auth = ref.watch(rbAuthProvider);
  final controller = StreamController<SessionState>();
  controller.add(auth.state);
  final subscription = auth.states.listen(
    controller.add,
    onError: controller.addError,
    onDone: controller.close,
  );
  ref.onDispose(() {
    subscription.cancel();
    controller.close();
  });
  return controller.stream;
});
