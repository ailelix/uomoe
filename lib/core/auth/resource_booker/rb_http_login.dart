import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import '../../common/error_mapping.dart';
import '../../common/service.dart';
import 'rb_config.dart';
import 'rb_token.dart';
import 'shib_page.dart';

class RbCredentials {
  const RbCredentials({required this.username, required this.password});

  final String username;
  final String password;

  factory RbCredentials.fromJson(Map<String, Object?> json) {
    return RbCredentials(
      username: json['username'] as String,
      password: json['password'] as String,
    );
  }

  Map<String, Object?> toJson() => {
        'username': username,
        'password': password,
      };
}

sealed class RbHttpLoginResult {
  const RbHttpLoginResult();
}

final class RbHttpLoginSuccess extends RbHttpLoginResult {
  const RbHttpLoginSuccess(this.token);
  final RbToken token;
}

final class RbHttpLoginNeedsInteractive extends RbHttpLoginResult {
  const RbHttpLoginNeedsInteractive(this.reason);
  final String reason;
}

/// Replays Resource Booker OAuth + Shibboleth SAML redirects over plain HTTP.
class RbHttpLogin {
  RbHttpLogin({
    required this.dio,
    required this.jar,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Dio dio;
  final CookieJar jar;
  final DateTime Function() _clock;

  static const int maxHops = 20;

  Future<RbHttpLoginResult> run(
    RbConfig config, {
    RbCredentials? credentials,
  }) async {
    var nextUri = config.buildAuthorizeUri();
    Map<String, String>? nextForm;
    var staleRestarts = 0;

    for (var hop = 0; hop < maxHops; hop++) {
      final response = await _sendHop(nextUri, form: nextForm);
      nextForm = null;

      await _saveCookies(nextUri, response.headers);

      final status = response.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null || location.isEmpty) {
          return const RbHttpLoginNeedsInteractive('missing redirect location');
        }
        final resolved = nextUri.resolve(location);
        final token = rbTokenFromRedirect(
          resolved,
          config.redirectUrl,
          clock: _clock,
        );
        if (token != null) {
          return RbHttpLoginSuccess(token);
        }
        nextUri = resolved;
        continue;
      }

      if (status == 200) {
        final html = response.data ?? '';
        switch (classifyShibPage(nextUri, html)) {
          case ShibAutoPost(:final action, :final fields):
            nextUri = action;
            nextForm = fields;
          case ShibLoginForm(:final action, :final hiddenFields):
            if (credentials == null) {
              return const RbHttpLoginNeedsInteractive('password required');
            }
            nextUri = action;
            nextForm = {
              ...hiddenFields,
              'j_username': credentials.username,
              'j_password': credentials.password,
              '_eventId_proceed': '',
            };
          case ShibStaleRequest():
            if (staleRestarts >= 1) {
              return const RbHttpLoginNeedsInteractive('stale request');
            }
            staleRestarts++;
            nextUri = config.buildAuthorizeUri();
          case ShibUnknown():
            return const RbHttpLoginNeedsInteractive('unrecognised page');
        }
        continue;
      }

      return RbHttpLoginNeedsInteractive('unexpected status $status');
    }

    return const RbHttpLoginNeedsInteractive('too many redirects');
  }

  Future<Response<String>> _sendHop(
    Uri uri, {
    Map<String, String>? form,
  }) async {
    final cookies = await jar.loadForRequest(uri);
    final cookieHeader = cookies.isEmpty
        ? null
        : cookies.map((c) => '${c.name}=${c.value}').join('; ');
    final headers = <String, Object?>{
      HttpHeaders.cookieHeader: ?cookieHeader,
    };
    final options = Options(
      followRedirects: false,
      validateStatus: (s) => s != null && s < 500,
      responseType: ResponseType.plain,
      headers: headers,
      contentType:
          form == null ? null : Headers.formUrlEncodedContentType,
    );

    try {
      if (form == null) {
        return await dio.get<String>(uri.toString(), options: options);
      }
      final body = form.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
          )
          .join('&');
      return await dio.post<String>(
        uri.toString(),
        data: body,
        options: options,
      );
    } on DioException catch (e) {
      throw mapDioException(e, Service.resourceBooker);
    }
  }

  Future<void> _saveCookies(Uri uri, Headers headers) async {
    final rawList = headers[HttpHeaders.setCookieHeader];
    if (rawList == null || rawList.isEmpty) return;
    final parsed = <Cookie>[];
    for (final raw in rawList) {
      try {
        parsed.add(Cookie.fromSetCookieValue(raw));
      } catch (_) {
        // Ignore malformed Set-Cookie header.
      }
    }
    if (parsed.isNotEmpty) {
      await jar.saveFromResponse(uri, parsed);
    }
  }
}
