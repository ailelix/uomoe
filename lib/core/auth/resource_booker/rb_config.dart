import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

import '../../common/error_mapping.dart';
import '../../common/errors.dart';
import '../../common/service.dart';

const rbSiteOrigin = 'https://resourcebooker.manchester.ac.uk';
const rbScope = '50D3EB5E-6BD2-44F1-830C-F5725CAF7F49';

/// Extracts the versioned Scientia API base URL from the Resource Booker
/// homepage HTML `<meta name="scientia-resourcebooker/config/environment">`.
Uri parseRbApiBase(String homepageHtml) {
  final doc = html_parser.parse(homepageHtml);
  final meta = doc.querySelector(
    'meta[name="scientia-resourcebooker/config/environment"]',
  );
  final raw = meta?.attributes['content'];
  if (raw == null || raw.isEmpty) {
    throw const ServiceFailureException(
      'Missing Resource Booker environment meta tag',
    );
  }
  try {
    final decoded = jsonDecode(Uri.decodeComponent(raw));
    if (decoded is! Map) {
      throw const FormatException('Config meta is not a JSON object');
    }
    final api = decoded['API'];
    if (api is! Map) {
      throw const FormatException('Missing API section in config meta');
    }
    final host = (api['HOST'] as String?)?.replaceAll(RegExp(r'/+$'), '');
    final ns = (api['NAMESPACE'] as String?)?.replaceAll(RegExp(r'^/+|/+$'), '');
    if (host == null || host.isEmpty || ns == null || ns.isEmpty) {
      throw const FormatException('Incomplete API host/namespace');
    }
    return Uri.parse('$host/$ns/');
  } catch (e) {
    throw ServiceFailureException(
      'Malformed Resource Booker environment config',
      cause: e,
    );
  }
}

class RbConfig {
  const RbConfig({
    required this.apiBase,
    required this.clientId,
    required this.authorizeUrl,
    required this.redirectUrl,
    this.entityId,
  });

  final Uri apiBase;
  final String clientId;
  final Uri authorizeUrl;
  final Uri redirectUrl;
  final String? entityId;

  Uri buildAuthorizeUri() {
    final query = <String, String>{
      ...authorizeUrl.queryParameters,
      'response_type': 'token',
      'client_id': clientId,
      'redirect_uri': redirectUrl.toString(),
      'scope': rbScope,
      if (entityId != null && entityId!.isNotEmpty) 'entityID': entityId!,
    };
    return authorizeUrl.replace(queryParameters: query);
  }
}

class RbConfigApi {
  RbConfigApi(this.dio);

  final Dio dio;

  Future<RbConfig> fetch() async {
    try {
      final home = await dio.get<String>(
        '$rbSiteOrigin/',
        options: Options(responseType: ResponseType.plain),
      );
      final apiBase = parseRbApiBase(home.data ?? '');
      final configResp = await dio.get<Object?>(
        apiBase.resolve('WebsiteConfig').toString(),
        options: Options(
          headers: {
            'Origin': rbSiteOrigin,
            'Referer': '$rbSiteOrigin/',
          },
        ),
      );
      final raw = configResp.data;
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! Map) {
        throw const ServiceFailureException('Malformed WebsiteConfig response');
      }
      final clientId = decoded['ClientId'];
      final baseUrl = decoded['BaseUrl'];
      final redirectUrl = decoded['RedirectUrl'];
      final entityId = decoded['EntityId'];
      if (clientId is! String ||
          baseUrl is! String ||
          redirectUrl is! String) {
        throw const ServiceFailureException('Incomplete WebsiteConfig response');
      }
      return RbConfig(
        apiBase: apiBase,
        clientId: clientId,
        authorizeUrl: Uri.parse(baseUrl),
        redirectUrl: Uri.parse(redirectUrl),
        entityId: entityId is String ? entityId : null,
      );
    } on CoreException {
      rethrow;
    } on DioException catch (e) {
      throw mapDioException(e, Service.resourceBooker);
    } catch (e) {
      throw ServiceFailureException(
        'Failed to fetch Resource Booker config',
        cause: e,
      );
    }
  }
}
