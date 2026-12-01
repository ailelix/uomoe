import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/canvas/pkce.dart';

void main() {
  test('challengeFor matches RFC 7636 Appendix B vector', () {
    expect(
      Pkce.challengeFor('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
  });

  test('generate creates 86-char URL-safe verifier and matching S256 challenge', () {
    final pkce = Pkce.generate(Random(12345));
    expect(pkce.verifier.length, 86);
    expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(pkce.verifier), isTrue);
    expect(pkce.challenge, Pkce.challengeFor(pkce.verifier));
  });
}
