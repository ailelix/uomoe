import '../auth/canvas/canvas_constants.dart';
import '../common/errors.dart';
import 'canvas_http.dart';
import 'models/json_helpers.dart';

class WebSessionApi {
  WebSessionApi(this._http);

  final CanvasHttp _http;

  static const _sessionTokenUrl = 'https://$canvasDomain/login/session_token';

  Future<Uri> authenticatedUrl(Uri target) {
    return _http.getNetworkOnly(
      _sessionTokenUrl,
      (json) {
        final map = asJsonMap(json);
        final rawUrl = map['session_url'];
        if (rawUrl is! String || rawUrl.isEmpty) {
          throw const ServiceFailureException(
            'Missing session_url from Canvas login/session_token',
          );
        }
        return Uri.parse(rawUrl);
      },
      query: {'return_to': target.toString()},
    );
  }
}
