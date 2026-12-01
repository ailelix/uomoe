import 'dart:async';

/// Deduplicates concurrent invocations so waiters share the in-flight [Future].
class SingleFlight<T> {
  Future<T>? _inFlight;

  Future<T> run(Future<T> Function() task) {
    final existing = _inFlight;
    if (existing != null) return existing;

    final future = task();
    _inFlight = future;
    unawaited(
      future.then<void>(
        (_) => _clear(future),
        onError: (Object _, StackTrace _) => _clear(future),
      ),
    );
    return future;
  }

  void _clear(Future<T> future) {
    if (identical(_inFlight, future)) {
      _inFlight = null;
    }
  }
}
