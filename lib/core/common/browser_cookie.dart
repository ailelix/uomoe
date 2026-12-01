import 'package:cookie_jar/cookie_jar.dart';

/// Serializable representation of a browser cookie, including `HttpOnly` ones.
class BrowserCookie {
  const BrowserCookie({
    required this.name,
    required this.value,
    required this.domain,
    required this.path,
    this.expires,
    this.secure = false,
    this.httpOnly = false,
  });

  final String name;
  final String value;
  final String domain;
  final String path;
  final DateTime? expires;
  final bool secure;
  final bool httpOnly;

  factory BrowserCookie.fromJson(Map<String, Object?> json) {
    final rawExpires = json['expires'];
    return BrowserCookie(
      name: json['name'] as String,
      value: json['value'] as String,
      domain: json['domain'] as String,
      path: (json['path'] as String?) ?? '/',
      expires: rawExpires is String ? DateTime.parse(rawExpires) : null,
      secure: (json['secure'] as bool?) ?? false,
      httpOnly: (json['httpOnly'] as bool?) ?? false,
    );
  }

  factory BrowserCookie.fromJarCookie(Cookie cookie, String fallbackDomain) {
    return BrowserCookie(
      name: cookie.name,
      value: cookie.value,
      domain: cookie.domain ?? fallbackDomain,
      path: cookie.path ?? '/',
      expires: cookie.expires,
      secure: cookie.secure,
      httpOnly: cookie.httpOnly,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'value': value,
    'domain': domain,
    'path': path,
    'expires': expires?.toUtc().toIso8601String(),
    'secure': secure,
    'httpOnly': httpOnly,
  };

  Cookie toJarCookie() {
    return Cookie(name, value)
      ..domain = domain
      ..path = path
      ..expires = expires
      ..secure = secure
      ..httpOnly = httpOnly;
  }
}
