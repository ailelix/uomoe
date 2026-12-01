import 'dart:async';

import 'package:dio/dio.dart';

import '../../common/errors.dart';
import '../../common/service.dart';
import '../../common/single_flight.dart';
import '../../storage/session_store.dart';
import '../login_browser/login_browser.dart';
import '../service_auth.dart';
import 'canvas_constants.dart';
import 'canvas_oauth.dart';
import 'pkce.dart';

/// Manages Canvas OAuth login, Session persistence, and 401 token refresh.
class CanvasAuth implements ServiceAuth {
  CanvasAuth({
    required this._sessions,
    required this._browser,
    required this._oauth,
    required this._clearServiceData,
  });

  final SessionStore _sessions;
  final LoginBrowser _browser;
  final CanvasOAuthApi _oauth;
  final Future<void> Function() _clearServiceData;

  final _stateController = StreamController<SessionState>.broadcast();
  final _refreshFlight = SingleFlight<String>();

  SessionState _state = SessionState.signedOut;
  CanvasClientCredentials? _client;
  CanvasTokens? _tokens;
  Dio? _attachedDio;
  int _generation = 0;

  @override
  Service get service => Service.canvas;

  @override
  SessionState get state => _state;

  @override
  Stream<SessionState> get states => _stateController.stream;

  int? get userId => _tokens?.userId;

  late final Interceptor interceptor = _CanvasAuthInterceptor(this);

  /// Binds the API [Dio] used to replay retried requests after a 401 refresh.
  void attachDio(Dio dio) {
    _attachedDio = dio;
  }

  void _setState(SessionState next) {
    if (_state == next) return;
    _state = next;
    _stateController.add(next);
  }

  Future<CanvasClientCredentials?> _loadClient() async {
    if (_client != null) return _client;
    final json = await _sessions.read(Service.canvas, SessionSlots.client);
    if (json == null) return null;
    try {
      return _client = CanvasClientCredentials.fromJson(json);
    } catch (_) {
      await _sessions.delete(Service.canvas, SessionSlots.client);
      return null;
    }
  }

  Future<CanvasTokens?> _loadTokens() async {
    if (_tokens != null) return _tokens;
    final json = await _sessions.read(Service.canvas, SessionSlots.token);
    if (json == null) return null;
    try {
      return _tokens = CanvasTokens.fromJson(json);
    } catch (_) {
      await _sessions.delete(Service.canvas, SessionSlots.token);
      return null;
    }
  }

  @override
  Future<void> restore() async {
    await _loadClient();
    final tokens = await _loadTokens();
    _setState(tokens != null ? SessionState.signedIn : SessionState.signedOut);
  }

  @override
  Future<LoginOutcome> login() async {
    var client = await _loadClient();
    if (client == null) {
      client = await _oauth.mobileVerify();
      _client = client;
      await _sessions.write(
        Service.canvas,
        SessionSlots.client,
        client.toJson(),
      );
    }

    final pkce = Pkce.generate();
    final authUrl = buildCanvasAuthorizeUrl(
      client: client,
      codeChallenge: pkce.challenge,
    );

    final result = await _browser.run(
      LoginBrowserRequest(
        initialUrl: authUrl,
        userAgent: canvasUserAgent,
        title: 'Canvas Sign In',
        isDone: (url) =>
            extractCanvasAuthCode(url) != null || isCanvasAccessDenied(url),
      ),
    );

    switch (result) {
      case LoginBrowserCancelled():
        return LoginOutcome.cancelled;
      case LoginBrowserCompleted(:final finalUrl):
        if (isCanvasAccessDenied(finalUrl)) {
          throw const ServerRejectedException(403, 'access_denied');
        }
        final code = extractCanvasAuthCode(finalUrl);
        if (code == null) {
          throw const ServiceFailureException('Missing Canvas authorization code');
        }
        final tokens = await _oauth.exchangeCode(
          client: client,
          code: code,
          codeVerifier: pkce.verifier,
        );
        _generation++;
        _tokens = tokens;
        await _sessions.write(
          Service.canvas,
          SessionSlots.token,
          tokens.toJson(),
        );
        _setState(SessionState.signedIn);
        return LoginOutcome.success;
    }
  }

  Future<String> accessToken() async {
    final tokens = await _loadTokens();
    if (tokens == null) {
      throw const NeedsLoginException(Service.canvas);
    }
    return tokens.accessToken;
  }

  Future<String> refreshAfterUnauthorized(String failedToken) {
    final startGen = _generation;
    return _refreshFlight.run(() async {
      if (_generation != startGen) {
        throw const NeedsLoginException(Service.canvas);
      }

      final current = await _loadTokens();
      final client = await _loadClient();
      if (current == null || client == null) {
        if (_generation == startGen) {
          _setState(SessionState.needsInteractiveLogin);
        }
        throw const NeedsLoginException(Service.canvas);
      }

      if (current.accessToken != failedToken) {
        return current.accessToken;
      }

      try {
        final newAccessToken = await _oauth.refresh(
          client: client,
          refreshToken: current.refreshToken,
        );
        if (_generation != startGen) {
          throw const NeedsLoginException(Service.canvas);
        }
        final updated = current.copyWith(accessToken: newAccessToken);
        _tokens = updated;
        await _sessions.write(
          Service.canvas,
          SessionSlots.token,
          updated.toJson(),
        );
        _setState(SessionState.signedIn);
        return newAccessToken;
      } on NeedsLoginException {
        if (_generation == startGen) {
          _setState(SessionState.needsInteractiveLogin);
        }
        rethrow;
      }
    });
  }

  void _markNeedsInteractiveLogin() {
    _setState(SessionState.needsInteractiveLogin);
  }

  @override
  Future<void> logout() async {
    _generation++;
    final tokens = await _loadTokens();
    final client = await _loadClient();
    _tokens = null;
    _client = null;
    if (tokens != null) {
      try {
        await _oauth.revoke(tokens.accessToken, baseUrl: client?.baseUrl);
      } catch (_) {
        // Best-effort revocation.
      }
    }
    await _clearServiceData();
    _setState(SessionState.signedOut);
  }
}

class _CanvasAuthInterceptor extends Interceptor {
  _CanvasAuthInterceptor(this._auth);

  final CanvasAuth _auth;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['User-Agent'] = canvasUserAgent;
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

    if (err.requestOptions.extra['_canvasAuthRetried'] == true) {
      _auth._markNeedsInteractiveLogin();
      handler.next(
        err.copyWith(error: const NeedsLoginException(Service.canvas)),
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
          _auth._attachedDio ?? (Dio()..httpClientAdapter = _auth._oauth.dio.httpClientAdapter);
      final retryOptions = err.requestOptions.copyWith(
        headers: {
          ...err.requestOptions.headers,
          'Authorization': 'Bearer $newToken',
        },
        extra: {
          ...err.requestOptions.extra,
          '_canvasAuthRetried': true,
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
