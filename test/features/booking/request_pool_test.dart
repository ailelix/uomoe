import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/booking/request_pool.dart';

void main() {
  test('never runs more than maxConcurrent', () async {
    final pool = RequestPool(maxConcurrent: 3);
    var running = 0;
    var maxSeen = 0;
    final gates = List.generate(10, (_) => Completer<void>());

    final futures = [
      for (final gate in gates)
        pool.run(() async {
          running++;
          if (running > maxSeen) maxSeen = running;
          await gate.future;
          running--;
        }),
    ];

    await Future<void>.delayed(Duration.zero);
    expect(running, 3);

    for (final gate in gates) {
      gate.complete();
      await Future<void>.delayed(Duration.zero);
    }
    await Future.wait(futures);

    expect(maxSeen, 3);
  });

  test('propagates errors without blocking the queue', () async {
    final pool = RequestPool(maxConcurrent: 1);

    final failing = pool.run<int>(() async => throw StateError('failed'));
    final succeeding = pool.run<int>(() async => 42);

    await expectLater(failing, throwsStateError);
    expect(await succeeding, 42);
  });
}
