import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/rb_token.dart';

String makeJwt(int expSeconds) {
  final header = base64UrlEncode(utf8.encode('{"alg":"RS256"}')).replaceAll('=', '');
  final payload =
      base64UrlEncode(utf8.encode('{"exp":$expSeconds}')).replaceAll('=', '');
  return '$header.$payload.sig';
}

void main() {
  final redirectUrl = Uri.parse('https://resourcebooker.manchester.ac.uk');

  test('rbTokenFromRedirect parses access_token and JWT exp', () {
    final jwt = makeJwt(2000000000);
    final url = Uri.parse(
      'https://resourcebooker.manchester.ac.uk/#access_token=$jwt&token_type=Bearer&expires_in=7200',
    );

    final token = rbTokenFromRedirect(url, redirectUrl);
    expect(token, isNotNull);
    expect(token!.accessToken, jwt);
    expect(token.expiresAt, DateTime.utc(2033, 5, 18, 3, 33, 20));
  });

  test('rbTokenFromRedirect returns null for non-redirect URL', () {
    expect(
      rbTokenFromRedirect(
        Uri.parse('https://shib.manchester.ac.uk/#access_token=abc'),
        redirectUrl,
      ),
      isNull,
    );
  });

  test('needsRefresh triggers 5 minutes before expiry', () {
    final exp = DateTime.utc(2026, 12, 1, 12, 0, 0);
    final token = RbToken(accessToken: 't', expiresAt: exp);

    expect(token.needsRefresh(exp.subtract(const Duration(minutes: 6))), isFalse);
    expect(token.needsRefresh(exp.subtract(const Duration(minutes: 4))), isTrue);
  });

  test('rbTokenFromStorageJson parses localStorage JSON fallback', () {
    final jwt = makeJwt(2000000000);
    final token = rbTokenFromStorageJson(
      jsonEncode({'access_token': jwt, 'expires_in': 7200}),
    );

    expect(token, isNotNull);
    expect(token!.accessToken, jwt);
    expect(token.expiresAt, DateTime.utc(2033, 5, 18, 3, 33, 20));
  });
}
