import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import '../../common/browser_cookie.dart';
import '../../common/errors.dart';
import '../../common/service.dart';
import '../../common/single_flight.dart';
import '../../storage/session_store.dart';
import '../login_browser/login_browser.dart';
import '../service_auth.dart';
import 'rb_config.dart';
import 'rb_http_login.dart';
import 'rb_token.dart';

/// Manages Resource Booker authentication, cookie-based Silent Refresh, and
/// optional password login.
class RbAuth implements ServiceAuth {
  RbAuth({
    required this._sessions,
    required this._browser,
    required this._configApi,
    required this._httpLoginFactory,
    required this._clearServiceData,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static final List<Uri> _sessionCookieUrls = [
    Uri.parse('https://sciauth-core.scientia.com'),
    Uri.parse('https://shib.manchester.ac.uk'),
  ];

  final SessionStore _sessions;
  final LoginBrowser _browser;
  final RbConfigApi _configApi;
  final RbHttpLogin Function(CookieJar jar) _httpLoginFactory;
  final Future<void> Function() _clearServiceData;
  final DateTime Function() _clock;

  final _stateController = StreamController<SessionState>.broadcast();
  final _configFlight = SingleFlight<RbConfig>();
  final _refreshFlight = SingleFlight<String>();

  SessionState _state = SessionState.signedOut;
  RbConfig? _cachedConfig;
  RbToken? _token;
  Dio? _attachedDio;
  int _generation = 0;

  @override
  Service get service => Service.resourceBooker;

  @override
  SessionState get state => _state;

  @override
  Stream<SessionState> get states => _stateController.stream;

  late final Interceptor interceptor = _RbAuthInterceptor(this);

  void attachDio(Dio dio) {
    _attachedDio = dio;
  }

  void _setState(SessionState next) {
    if (_state == next) return;
    _state = next;
    _stateController.add(next);
  }

  Future<RbConfig> config() {
    final existing = _cachedConfig;
    if (existing != null) return Future.value(existing);
    return _configFlight.run(() async {
      final again = _cachedConfig;
      if (again != null) return again;
      final fetched = await _configApi.fetch();
      _cachedConfig = fetched;
      return fetched;
    });
  }

  Future<RbToken?> _loadToken() async {
    if (_token != null) return _token;
    final json = await _sessions.read(Service.resourceBooker, SessionSlots.token);
    if (json == null) return null;
    try {
      return _token = RbToken.fromJson(json);
    } catch (_) {
      await _sessions.delete(Service.resourceBooker, SessionSlots.token);
      return null;
    }
  }

  Future<List<BrowserCookie>> _loadCookies() async {
    final json = await _sessions.read(
      Service.resourceBooker,
      SessionSlots.cookies,
    );
    final rawList = json?['items'];
    if (rawList is! List) return const [];
    final out = <BrowserCookie>[];
    for (final item in rawList) {
      if (item is Map) {
        try {
          out.add(BrowserCookie.fromJson(item.cast<String, Object?>()));
        } catch (_) {}
      }
    }
    return out;
  }

  Future<RbCredentials?> _loadCredentials() async {
    final json = await _sessions.read(
      Service.resourceBooker,
      SessionSlots.credentials,
    );
    if (json == null) return null;
    try {
      return RbCredentials.fromJson(json);
    } catch (_) {
      await _sessions.delete(Service.resourceBooker, SessionSlots.credentials);
      return null;
    }
  }

  @override
  Future<void> restore() async {
    final token = await _loadToken();
    _setState(token != null ? SessionState.signedIn : SessionState.signedOut);
  }

  @override
  Future<LoginOutcome> login() async {
    final cfg = await config();
    final result = await _browser.run(
      LoginBrowserRequest(
        initialUrl: cfg.buildAuthorizeUri(),
        title: 'Resource Booker Sign In',
        cookieUrls: _sessionCookieUrls,
        completionScript:
            "localStorage.getItem('scientia-session-authorization')",
        isDone: (u) =>
            rbTokenFromRedirect(u, cfg.redirectUrl, clock: _clock) != null ||
            u.host == cfg.redirectUrl.host,
      ),
    );

    switch (result) {
      case LoginBrowserCancelled():
        return LoginOutcome.cancelled;
      case LoginBrowserCompleted(:final finalUrl, :final cookies, :final scriptResult):
        final token =
            rbTokenFromRedirect(finalUrl, cfg.redirectUrl, clock: _clock) ??
                rbTokenFromStorageJson(
                  scriptResult is String ? scriptResult : null,
                  clock: _clock,
                );
        if (token == null) {
          throw const ServiceFailureException(
            'Missing Resource Booker access token',
          );
        }
        final filtered = cookies.where(_isSessionCookieHost).toList();
        _generation++;
        await _persistSession(token, filtered);
        return LoginOutcome.success;
    }
  }

  Future<LoginOutcome> loginWithPassword(
    RbCredentials credentials, {
    required bool remember,
  }) async {
    final cfg = await config();
    final jar = CookieJar();
    final result = await _httpLoginFactory(jar).run(
      cfg,
      credentials: credentials,
    );

    switch (result) {
      case RbHttpLoginSuccess(:final token):
        final cookies = await _extractCookiesFromJar(jar);
        _generation++;
        if (remember) {
          await _sessions.write(
            Service.resourceBooker,
            SessionSlots.credentials,
            credentials.toJson(),
          );
        } else {
          await _sessions.delete(
            Service.resourceBooker,
            SessionSlots.credentials,
          );
        }
        await _persistSession(token, cookies);
        return LoginOutcome.success;
      case RbHttpLoginNeedsInteractive():
        return login();
    }
  }

  Future<bool> get remembersPassword async {
    return (await _loadCredentials()) != null;
  }

  Future<void> forgetPassword() {
    return _sessions.delete(Service.resourceBooker, SessionSlots.credentials);
  }

  Future<String> accessToken() async {
    final token = await _loadToken();
    if (token == null) {
      throw const NeedsLoginException(Service.resourceBooker);
    }
    if (token.needsRefresh(_clock())) {
      return _silentRefresh(
        failedToken: token.accessToken,
        allowIfAlreadyFresh: false,
      );
    }
    return token.accessToken;
  }

  Future<String> refreshAfterUnauthorized(String failedToken) {
    return _silentRefresh(
      failedToken: failedToken,
      allowIfAlreadyFresh: true,
    );
  }

  Future<String> _silentRefresh({
    required String failedToken,
    required bool allowIfAlreadyFresh,
  }) {
    final startGen = _generation;
    return _refreshFlight.run(() async {
      if (_generation != startGen) {
        throw const NeedsLoginException(Service.resourceBooker);
      }

      final current = await _loadToken();
      if (current == null) {
        if (_generation == startGen) {
          _setState(SessionState.needsInteractiveLogin);
        }
        throw const NeedsLoginException(Service.resourceBooker);
      }

      if (allowIfAlreadyFresh &&
          current.accessToken != failedToken &&
          !current.needsRefresh(_clock())) {
        return current.accessToken;
      }

      final cfg = await config();
      final jar = CookieJar();
      for (final cookie in await _loadCookies()) {
        final rawHost = cookie.domain.startsWith('.')
            ? cookie.domain.substring(1)
            : cookie.domain;
        if (rawHost.isEmpty) continue;
        await jar.saveFromResponse(
          Uri.https(rawHost),
          [cookie.toJarCookie()],
        );
      }
      final credentials = await _loadCredentials();
      final result = await _httpLoginFactory(jar).run(
        cfg,
        credentials: credentials,
      );

      if (_generation != startGen) {
        throw const NeedsLoginException(Service.resourceBooker);
      }

      switch (result) {
        case RbHttpLoginSuccess(:final token):
          final updatedCookies = await _extractCookiesFromJar(jar);
          await _persistSession(token, updatedCookies);
          return token.accessToken;
        case RbHttpLoginNeedsInteractive():
          _setState(SessionState.needsInteractiveLogin);
          throw const NeedsLoginException(Service.resourceBooker);
      }
    });
  }

  Future<void> _persistSession(
    RbToken token,
    List<BrowserCookie> cookies,
  ) async {
    _token = token;
    await _sessions.write(
      Service.resourceBooker,
      SessionSlots.token,
      token.toJson(),
    );
    await _sessions.write(
      Service.resourceBooker,
      SessionSlots.cookies,
      {
        'items': [for (final c in cookies) c.toJson()],
      },
    );
    _setState(SessionState.signedIn);
  }

  Future<List<BrowserCookie>> _extractCookiesFromJar(CookieJar jar) async {
    final byKey = <String, BrowserCookie>{};
    for (final url in _sessionCookieUrls) {
      for (final c in await jar.loadForRequest(url)) {
        final bc = BrowserCookie.fromJarCookie(c, url.host);
        byKey['${bc.domain}|${bc.path}|${bc.name}'] = bc;
      }
    }
    return byKey.values.toList(growable: false);
  }

  bool _isSessionCookieHost(BrowserCookie cookie) {
    final host =
        cookie.domain.startsWith('.') ? cookie.domain.substring(1) : cookie.domain;
    return _sessionCookieUrls.any(
      (u) => u.host == host || u.host.endsWith('.$host'),
    );
  }

  void _markNeedsInteractiveLogin() {
    _setState(SessionState.needsInteractiveLogin);
  }

  @override
  Future<void> logout() async {
    _generation++;
    _token = null;
    await _clearServiceData();
    _setState(SessionState.signedOut);
  }
}

class _RbAuthInterceptor extends Interceptor {
  _RbAuthInterceptor(this._auth);

  final RbAuth _auth;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.headers.containsKey('Authorization')) {
      handler.next(options);
      return;
    }
    try {
      final token = await _auth.accessToken();
      options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    } on CoreException catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }

    if (err.requestOptions.extra['_rbAuthRetried'] == true) {
      _auth._markNeedsInteractiveLogin();
      handler.next(
        err.copyWith(error: const NeedsLoginException(Service.resourceBooker)),
      );
      return;
    }

    final authHeader = err.requestOptions.headers['Authorization'];
    final failedToken = authHeader is String && authHeader.startsWith('Bearer ')
        ? authHeader.substring('Bearer '.length)
        : '';

    try {
      final newToken = await _auth.refreshAfterUnauthorized(failedToken);
      final retryDio =
          _auth._attachedDio ?? (Dio()..httpClientAdapter = _auth._configApi.dio.httpClientAdapter);
      final retryOptions = err.requestOptions.copyWith(
        headers: {
          ...err.requestOptions.headers,
          'Authorization': 'Bearer $newToken',
        },
        extra: {
          ...err.requestOptions.extra,
          '_rbAuthRetried': true,
        },
      );
      final response = await retryDio.fetch<Object?>(retryOptions);
      handler.resolve(response);
    } on CoreException catch (e) {
      handler.next(err.copyWith(error: e));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
