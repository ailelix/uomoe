import '../common/errors.dart';
import 'canvas_http.dart';
import 'models/json_helpers.dart';

class ExternalToolsApi {
  ExternalToolsApi(this._http);

  final CanvasHttp _http;

  static const _tabIdPrefix = 'context_external_tool_';

  Future<Uri> launchUrlForTab({
    required int courseId,
    required String tabId,
  }) async {
    if (!tabId.startsWith(_tabIdPrefix)) {
      throw ServiceFailureException('Invalid external tool tab id: $tabId');
    }
    final toolId = int.tryParse(tabId.substring(_tabIdPrefix.length));
    if (toolId == null) {
      throw ServiceFailureException('Invalid external tool tab id: $tabId');
    }

    return _http.getNetworkOnly(
      'courses/$courseId/external_tools/sessionless_launch',
      _parseLaunchUrl,
      query: {'id': toolId},
    );
  }

  /// Resolves a one-time Canvas external tool launch URL for [toolUrl] in
  /// [courseId].
  Future<Uri> sessionlessLaunchUrl({
    required int courseId,
    required Uri toolUrl,
  }) {
    return _http.getNetworkOnly(
      'courses/$courseId/external_tools/sessionless_launch',
      _parseLaunchUrl,
      query: {'url': toolUrl.toString()},
    );
  }

  static Uri _parseLaunchUrl(Object? json) {
    final map = asJsonMap(json);
    final rawUrl = map['url'];
    if (rawUrl is! String || rawUrl.isEmpty) {
      throw const ServiceFailureException(
        'Missing launch URL from external tool',
      );
    }
    return Uri.parse(rawUrl);
  }
}
