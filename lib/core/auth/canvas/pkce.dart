import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PKCE S256 verifier and challenge pair (RFC 7636).
class Pkce {
  const Pkce._({required this.verifier, required this.challenge});

  final String verifier;
  final String challenge;

  factory Pkce.generate([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(64, (_) => rng.nextInt(256));
    final verifier = base64UrlEncode(bytes).replaceAll('=', '');
    return Pkce._(verifier: verifier, challenge: challengeFor(verifier));
  }

  static String challengeFor(String verifier) {
    final digest = sha256.convert(ascii.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }
}
