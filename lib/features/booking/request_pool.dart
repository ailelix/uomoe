import 'dart:async';
import 'dart:collection';

/// Limits how many Resource Booker requests run at once.
///
/// A finished task hands its slot directly to the next waiter, so the active
/// count never exceeds [maxConcurrent].
class RequestPool {
  RequestPool({this.maxConcurrent = 6}) : assert(maxConcurrent > 0);

  final int maxConcurrent;
  int _active = 0;
  final Queue<Completer<void>> _waiters = Queue();

  Future<T> run<T>(Future<T> Function() task) async {
    if (_active >= maxConcurrent) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    } else {
      _active++;
    }

    try {
      return await task();
    } finally {
      if (_waiters.isNotEmpty) {
        _waiters.removeFirst().complete();
      } else {
        _active--;
      }
    }
  }
}
