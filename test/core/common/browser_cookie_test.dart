import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/browser_cookie.dart';

void main() {
  test('toJson/fromJson round-trip preserves httpOnly, secure, and expires', () {
    final expires = DateTime.utc(2027, 1, 15, 12, 30, 0);
    final cookie = BrowserCookie(
      name: 'JSESSIONID',
      value: 'abc123',
      domain: 'shib.manchester.ac.uk',
      path: '/idp',
      expires: expires,
      secure: true,
      httpOnly: true,
    );

    final decoded = BrowserCookie.fromJson(cookie.toJson());
    expect(decoded.name, 'JSESSIONID');
    expect(decoded.value, 'abc123');
    expect(decoded.domain, 'shib.manchester.ac.uk');
    expect(decoded.path, '/idp');
    expect(decoded.expires, expires);
    expect(decoded.secure, isTrue);
    expect(decoded.httpOnly, isTrue);
  });

  test('toJarCookie and fromJarCookie preserve fields', () {
    final expires = DateTime.utc(2027, 5, 1, 8, 0, 0);
    final cookie = BrowserCookie(
      name: 'sid',
      value: 'xyz',
      domain: '.scientia.com',
      path: '/',
      expires: expires,
      secure: true,
      httpOnly: true,
    );

    final jarCookie = cookie.toJarCookie();
    expect(jarCookie.name, 'sid');
    expect(jarCookie.value, 'xyz');
    expect(jarCookie.domain, '.scientia.com');
    expect(jarCookie.path, '/');
    expect(jarCookie.expires, expires);
    expect(jarCookie.secure, isTrue);
    expect(jarCookie.httpOnly, isTrue);

    final roundTrip = BrowserCookie.fromJarCookie(jarCookie, 'fallback.example');
    expect(roundTrip.domain, '.scientia.com');
    expect(roundTrip.httpOnly, isTrue);
  });
}
