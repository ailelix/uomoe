import 'dart:convert';

import 'package:dio/dio.dart';

import '../../common/error_mapping.dart';
import '../../common/errors.dart';
import '../../common/service.dart';
import 'canvas_constants.dart';

class CanvasClientCredentials {
  const CanvasClientCredentials({
    required this.clientId,
    required this.clientSecret,
    required this.baseUrl,
  });

  final String clientId;
  final String clientSecret;
  final Uri baseUrl;

  factory CanvasClientCredentials.fromJson(Map<String, Object?> json) {
    return CanvasClientCredentials(
      clientId: json['clientId'] as String,
      clientSecret: json['clientSecret'] as String,
      baseUrl: Uri.parse(json['baseUrl'] as String),
    );
  }

  Map<String, Object?> toJson() => {
    'clientId': clientId,
    'clientSecret': clientSecret,
    'baseUrl': baseUrl.toString(),
  };
}

class CanvasTokens {
  const CanvasTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
  });

  final String accessToken;
  final String refreshToken;
  final int userId;

  CanvasTokens copyWith({String? accessToken}) => CanvasTokens(
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken,
    userId: userId,
  );

  factory CanvasTokens.fromJson(Map<String, Object?> json) {
    return CanvasTokens(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      userId: (json['userId'] as num).toInt(),
    );
  }

  Map<String, Object?> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'userId': userId,
  };
}

Uri buildCanvasAuthorizeUrl({
  required CanvasClientCredentials client,
  required String codeChallenge,
}) {
  return client.baseUrl.replace(
    path: '/login/oauth2/auth',
    queryParameters: {
      'client_id': client.clientId,
      'response_type': 'code',
      'mobile': '1',
      'purpose': 'uomoe',
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'redirect_uri': canvasRedirectUri,
    },
  );
}

String? extractCanvasAuthCode(Uri url) {
  final raw = url.toString();
  for (final marker in const [
    '/canvas/login?code=',
    'login/oauth2/auth?code=',
  ]) {
    final idx = raw.indexOf(marker);
    if (idx != -1) {
      final start = idx + marker.length;
      final amp = raw.indexOf('&', start);
      final code = amp == -1 ? raw.substring(start) : raw.substring(start, amp);
      return code.isEmpty ? null : Uri.decodeComponent(code);
    }
  }
  return null;
}

bool isCanvasAccessDenied(Uri url) {
  final raw = url.toString();
  return raw.contains('/canvas/login?error=access_denied') ||
      raw.contains('/login/oauth2/auth?error=access_denied');
}

/// Low-level Canvas OAuth HTTP calls (`mobile_verify`, token exchange/refresh/revoke).
class CanvasOAuthApi {
  CanvasOAuthApi(this.dio);

  final Dio dio;

  Future<CanvasClientCredentials> mobileVerify() async {
    try {
      final response = await dio.get<Object?>(
        mobileVerifyUrl,
        queryParameters: {
          'domain': canvasDomain,
          'user_agent': canvasUserAgent,
        },
        options: Options(headers: {'User-Agent': canvasUserAgent}),
      );
      final map = _asJsonMap(response.data);
      if (map['authorized'] != true || map['result'] != 0) {
        throw ServiceFailureException(
          'Canvas mobile_verify rejected client (result=${map['result']})',
        );
      }
      final clientId = map['client_id'];
      final clientSecret = map['client_secret'];
      final baseUrl = map['base_url'];
      if (clientId is! String ||
          clientSecret is! String ||
          baseUrl is! String) {
        throw const ServiceFailureException('Malformed mobile_verify response');
      }
      return CanvasClientCredentials(
        clientId: clientId,
        clientSecret: clientSecret,
        baseUrl: Uri.parse(baseUrl),
      );
    } on CoreException {
      rethrow;
    } on DioException catch (e) {
      throw mapDioException(e, Service.canvas);
    } catch (e) {
      throw ServiceFailureException('Failed to verify Canvas domain', cause: e);
    }
  }

  Future<CanvasTokens> exchangeCode({
    required CanvasClientCredentials client,
    required String code,
    required String codeVerifier,
  }) async {
    try {
      final body = _encodeTokenForm({
        'client_id': client.clientId,
        'client_secret': client.clientSecret,
        'code': code,
        'code_verifier': codeVerifier,
        'grant_type': 'authorization_code',
      });
      final response = await dio.post<Object?>(
        client.baseUrl.resolve('/login/oauth2/token').toString(),
        data: body,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {'User-Agent': canvasUserAgent},
        ),
      );
      final map = _asJsonMap(response.data);
      final accessToken = map['access_token'];
      final refreshToken = map['refresh_token'];
      final user = map['user'];
      final userId = user is Map ? user['id'] : null;
      if (accessToken is! String || refreshToken is! String || userId is! num) {
        throw const ServiceFailureException('Malformed Canvas token response');
      }
      return CanvasTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        userId: userId.toInt(),
      );
    } on CoreException {
      rethrow;
    } on DioException catch (e) {
      throw mapDioException(e, Service.canvas);
    } catch (e) {
      throw ServiceFailureException('Failed to exchange Canvas code', cause: e);
    }
  }

  Future<String> refresh({
    required CanvasClientCredentials client,
    required String refreshToken,
  }) async {
    try {
      final body = _encodeTokenForm({
        'client_id': client.clientId,
        'client_secret': client.clientSecret,
        'refresh_token': refreshToken,
        'grant_type': 'refresh_token',
      });
      final response = await dio.post<Object?>(
        client.baseUrl.resolve('/login/oauth2/token').toString(),
        data: body,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {'User-Agent': canvasUserAgent},
        ),
      );
      final map = _asJsonMap(response.data);
      final accessToken = map['access_token'];
      if (accessToken is! String || accessToken.isEmpty) {
        throw const ServiceFailureException(
          'Malformed Canvas refresh response',
        );
      }
      return accessToken;
    } on CoreException {
      rethrow;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 401) {
        throw NeedsLoginException(
          Service.canvas,
          detail: _refreshRejectionDetail(status!, e.response?.data),
        );
      }
      throw mapDioException(e, Service.canvas);
    } catch (e) {
      throw ServiceFailureException('Failed to refresh Canvas token', cause: e);
    }
  }

  /// Builds a non-secret reason from an OAuth error body
  /// (`{"error": …, "error_description": …}`); never includes tokens.
  static String _refreshRejectionDetail(int status, Object? body) {
    Object? decoded = body;
    if (body is String) {
      try {
        decoded = jsonDecode(body);
      } on FormatException {
        decoded = null;
      }
    }
    String? field(String key) {
      if (decoded is! Map) return null;
      final v = decoded[key];
      if (v is! String || v.isEmpty) return null;
      return v.length > 200 ? v.substring(0, 200) : v;
    }

    final error = field('error') ?? 'unknown_error';
    final description = field('error_description');
    return 'refresh rejected: HTTP $status $error'
        '${description == null ? '' : ' ($description)'}';
  }

  Future<void> revoke(String accessToken, {Uri? baseUrl}) async {
    final target = (baseUrl ?? Uri.https(canvasDomain)).resolve(
      '/login/oauth2/token',
    );
    await dio.delete<Object?>(
      target.toString(),
      options: Options(
        headers: {
          'Authorization': 'Bearer $accessToken',
          'User-Agent': canvasUserAgent,
        },
      ),
    );
  }
}

String _encodeTokenForm(Map<String, String> fields) {
  final parts = <String>[
    for (final entry in fields.entries)
      '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}',
    'redirect_uri=$canvasRedirectUri',
  ];
  return parts.join('&');
}

Map<String, Object?> _asJsonMap(Object? data) {
  final decoded = data is String ? jsonDecode(data) : data;
  if (decoded is Map<String, Object?>) return decoded;
  if (decoded is Map) return decoded.cast<String, Object?>();
  throw const ServiceFailureException('Expected JSON object from Canvas OAuth');
}
