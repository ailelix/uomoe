import 'dart:convert';

class RbToken {
  const RbToken({required this.accessToken, required this.expiresAt});

  final String accessToken;
  final DateTime expiresAt;

  bool needsRefresh(DateTime now) {
    return !now.isBefore(expiresAt.subtract(const Duration(minutes: 5)));
  }

  factory RbToken.fromJson(Map<String, Object?> json) {
    return RbToken(
      accessToken: json['accessToken'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
    );
  }

  Map<String, Object?> toJson() => {
        'accessToken': accessToken,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      };
}

RbToken? rbTokenFromRedirect(
  Uri url,
  Uri redirectUrl, {
  DateTime Function()? clock,
}) {
  if (url.scheme != redirectUrl.scheme || url.host != redirectUrl.host) {
    return null;
  }
  if (url.fragment.isEmpty) return null;

  final Map<String, String> params;
  try {
    params = Uri.splitQueryString(url.fragment);
  } on ArgumentError {
    return null;
  }
  final accessToken = params['access_token'];
  if (accessToken == null || accessToken.isEmpty) return null;

  final expiresIn = int.tryParse(params['expires_in'] ?? '') ?? 7200;
  final exp = _jwtExpiry(accessToken) ??
      (clock ?? DateTime.now)().toUtc().add(Duration(seconds: expiresIn));
  return RbToken(accessToken: accessToken, expiresAt: exp);
}

RbToken? rbTokenFromStorageJson(
  String? rawJson, {
  DateTime Function()? clock,
}) {
  if (rawJson == null || rawJson.isEmpty) return null;
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) return null;
    final accessToken = decoded['access_token'];
    if (accessToken is! String || accessToken.isEmpty) return null;
    final rawExpIn = decoded['expires_in'];
    final expiresIn = rawExpIn is num
        ? rawExpIn.toInt()
        : int.tryParse('$rawExpIn') ?? 7200;
    final exp = _jwtExpiry(accessToken) ??
        (clock ?? DateTime.now)().toUtc().add(Duration(seconds: expiresIn));
    return RbToken(accessToken: accessToken, expiresAt: exp);
  } catch (_) {
    return null;
  }
}

DateTime? _jwtExpiry(String jwt) {
  final parts = jwt.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    final map = jsonDecode(payload);
    if (map is! Map) return null;
    final exp = map['exp'];
    if (exp is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      exp.toInt() * 1000,
      isUtc: true,
    );
  } catch (_) {
    return null;
  }
}
