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

  group('priority', () {
    test('queued normal tasks start before queued background tasks', () async {
      final pool = RequestPool(maxConcurrent: 1);
      final order = <String>[];
      final gate = Completer<void>();

      final first = pool.run(() async {
        order.add('first');
        await gate.future;
      });
      final background = pool.run(
        () async => order.add('background'),
        priority: RequestPriority.background,
      );
      final normal = pool.run(() async => order.add('normal'));

      gate.complete();
      await Future.wait([first, background, normal]);

      expect(order, ['first', 'normal', 'background']);
    });

    test('background tasks never take more than maxBackground slots', () async {
      final pool = RequestPool(maxConcurrent: 6, maxBackground: 2);
      var running = 0;
      final gate = Completer<void>();

      final futures = [
        for (var i = 0; i < 5; i++)
          pool.run(() async {
            running++;
            await gate.future;
            running--;
          }, priority: RequestPriority.background),
      ];
      await Future<void>.delayed(Duration.zero);
      expect(running, 2);

      final normal = pool.run(() async => 'normal');
      expect(await normal, 'normal');

      gate.complete();
      await Future.wait(futures);
    });
  });

  group('retry', () {
    test('requeues a matching failure behind waiting tasks', () async {
      final pool = RequestPool(maxConcurrent: 1);
      final order = <String>[];
      var attempts = 0;

      final flaky = pool.run(() async {
        attempts++;
        order.add('flaky#$attempts');
        if (attempts == 1) throw TimeoutException('slow');
        return 'ok';
      }, retryIf: (e) => e is TimeoutException);
      final other = pool.run(() async => order.add('other'));

      expect(await flaky, 'ok');
      await other;
      expect(order, ['flaky#1', 'other', 'flaky#2']);
    });

    test('retries at most once', () async {
      final pool = RequestPool(maxConcurrent: 1);
      var attempts = 0;

      final result = pool.run<int>(() async {
        attempts++;
        throw TimeoutException('slow');
      }, retryIf: (e) => e is TimeoutException);

      await expectLater(result, throwsA(isA<TimeoutException>()));
      expect(attempts, 2);
    });

    test('does not retry failures retryIf rejects', () async {
      final pool = RequestPool(maxConcurrent: 1);
      var attempts = 0;

      final result = pool.run<int>(() async {
        attempts++;
        throw StateError('bad');
      }, retryIf: (e) => e is TimeoutException);

      await expectLater(result, throwsStateError);
      expect(attempts, 1);
    });
  });
}
