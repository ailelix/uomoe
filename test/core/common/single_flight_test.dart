import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/single_flight.dart';

void main() {
  test('concurrent calls share one execution', () async {
    var runs = 0;
    final c = Completer<int>();
    final sf = SingleFlight<int>();
    final a = sf.run(() {
      runs++;
      return c.future;
    });
    final b = sf.run(() {
      runs++;
      return c.future;
    });
    c.complete(7);
    expect(await Future.wait([a, b]), [7, 7]);
    expect(runs, 1);
  });

  test('next call after completion runs again', () async {
    var runs = 0;
    final sf = SingleFlight<int>();
    expect(await sf.run(() async => ++runs), 1);
    expect(await sf.run(() async => ++runs), 2);
    expect(runs, 2);
  });

  test('error is delivered to all waiters and cleared for subsequent calls', () async {
    var runs = 0;
    final c = Completer<int>();
    final sf = SingleFlight<int>();
    final a = sf.run(() {
      runs++;
      return c.future;
    });
    final b = sf.run(() {
      runs++;
      return c.future;
    });
    c.completeError(StateError('boom'));
    await expectLater(a, throwsStateError);
    await expectLater(b, throwsStateError);
    expect(runs, 1);

    expect(await sf.run(() async => ++runs), 2);
    expect(runs, 2);
  });
}
