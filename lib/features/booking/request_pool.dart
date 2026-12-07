import 'dart:async';
import 'dart:collection';

enum RequestPriority {
  /// What the student is looking at right now, e.g. a room's busy times.
  normal,

  /// Nice-to-have extras, e.g. room capacity. Only start when no normal task
  /// is waiting, and never fill more than [RequestPool.maxBackground] slots.
  background,
}

/// Limits how many Resource Booker requests run at once.
///
/// The active count never exceeds [maxConcurrent]. A task that fails with an
/// error accepted by `retryIf` is requeued once at the back of its queue, so
/// a stuck request gives its slot to the tasks waiting behind it.
class RequestPool {
  RequestPool({this.maxConcurrent = 6, this.maxBackground = 2})
    : assert(maxConcurrent > 0),
      assert(maxBackground > 0);

  final int maxConcurrent;
  final int maxBackground;

  int _active = 0;
  int _activeBackground = 0;
  final Queue<Completer<void>> _normal = Queue();
  final Queue<Completer<void>> _background = Queue();

  Future<T> run<T>(
    Future<T> Function() task, {
    RequestPriority priority = RequestPriority.normal,
    bool Function(Object error)? retryIf,
  }) async {
    try {
      return await _runOnce(task, priority);
    } catch (e) {
      if (retryIf == null || !retryIf(e)) rethrow;
      return _runOnce(task, priority);
    }
  }

  Future<T> _runOnce<T>(
    Future<T> Function() task,
    RequestPriority priority,
  ) async {
    final started = Completer<void>();
    (priority == RequestPriority.normal ? _normal : _background).add(started);
    _pump();
    await started.future;
    try {
      return await task();
    } finally {
      _active--;
      if (priority == RequestPriority.background) _activeBackground--;
      _pump();
    }
  }

  void _pump() {
    while (_active < maxConcurrent) {
      final Completer<void> job;
      if (_normal.isNotEmpty) {
        job = _normal.removeFirst();
      } else if (_background.isNotEmpty && _activeBackground < maxBackground) {
        job = _background.removeFirst();
        _activeBackground++;
      } else {
        return;
      }
      _active++;
      job.complete();
    }
  }
}
