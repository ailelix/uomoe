import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/browser_cookie.dart';
import 'login_browser.dart';

/// [LoginBrowser] backed by `flutter_inappwebview` for Android, iOS, macOS,
/// and Windows.
class InAppWebViewLoginBrowser implements LoginBrowser {
  InAppWebViewLoginBrowser(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Future<LoginBrowserResult> run(LoginBrowserRequest request) async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      throw StateError('NavigatorState is not attached for InAppWebViewLoginBrowser');
    }

    final cookieManager = CookieManager.instance();
    for (final url in {request.initialUrl, ...request.cookieUrls}) {
      await cookieManager.deleteCookies(
        url: WebUri.uri(url),
        domain: url.host,
      );
      await cookieManager.deleteCookies(url: WebUri.uri(url));
    }

    final result = await navigator.push<LoginBrowserResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _InAppLoginPage(request: request),
      ),
    );
    return result ?? const LoginBrowserCancelled();
  }
}

class _InAppLoginPage extends StatefulWidget {
  const _InAppLoginPage({required this.request});

  final LoginBrowserRequest request;

  @override
  State<_InAppLoginPage> createState() => _InAppLoginPageState();
}

class _InAppLoginPageState extends State<_InAppLoginPage> {
  InAppWebViewController? _controller;
  bool _finishing = false;
  int _staleRestarts = 0;

  Future<void> _finish(Uri url, {Object? scriptResult}) async {
    if (_finishing) return;
    _finishing = true;

    final cookies = <BrowserCookie>[];
    final cookieManager = CookieManager.instance();
    for (final cookieUrl in widget.request.cookieUrls) {
      final list = await cookieManager.getCookies(url: WebUri.uri(cookieUrl));
      for (final c in list) {
        cookies.add(
          BrowserCookie(
            name: c.name,
            value: c.value?.toString() ?? '',
            domain: c.domain ?? cookieUrl.host,
            path: c.path ?? '/',
            expires: c.expiresDate == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    c.expiresDate!,
                    isUtc: true,
                  ),
            secure: c.isSecure ?? false,
            httpOnly: c.isHttpOnly ?? false,
          ),
        );
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      LoginBrowserCompleted(
        finalUrl: url,
        cookies: cookies,
        scriptResult: scriptResult,
      ),
    );
  }

  Future<void> _handleDoneUrl(
    Uri url, {
    required bool pageLoaded,
  }) async {
    if (_finishing) return;
    final script = widget.request.completionScript;
    if (script != null && url.fragment.isEmpty) {
      if (!pageLoaded) return;
      final res = await _controller?.evaluateJavascript(source: script);
      await _finish(url, scriptResult: res);
      return;
    }
    await _finish(url);
  }

  Future<void> _checkStalePage() async {
    if (_finishing || _staleRestarts >= 2) return;
    final text = await _controller?.evaluateJavascript(
      source: 'document.body ? document.body.innerText : ""',
    );
    if (text is String && text.contains('Stale Request')) {
      _staleRestarts++;
      await _controller?.loadUrl(
        urlRequest: URLRequest(url: WebUri.uri(widget.request.initialUrl)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.request.title),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () =>
              Navigator.of(context).pop(const LoginBrowserCancelled()),
        ),
      ),
      body: InAppWebView(
        initialUrlRequest: URLRequest(
          url: WebUri.uri(widget.request.initialUrl),
        ),
        initialSettings: InAppWebViewSettings(
          userAgent: widget.request.userAgent ?? '',
          javaScriptEnabled: true,
        ),
        onWebViewCreated: (controller) => _controller = controller,
        shouldOverrideUrlLoading: (controller, navigationAction) async {
          final uri = navigationAction.request.url?.uriValue;
          if (uri != null && widget.request.isDone(uri)) {
            final needsLoadedScript =
                widget.request.completionScript != null && uri.fragment.isEmpty;
            if (!needsLoadedScript) {
              unawaited(_handleDoneUrl(uri, pageLoaded: false));
              return NavigationActionPolicy.CANCEL;
            }
          }
          return NavigationActionPolicy.ALLOW;
        },
        onLoadStop: (controller, webUri) async {
          final uri = webUri?.uriValue;
          if (uri != null && widget.request.isDone(uri)) {
            await _handleDoneUrl(uri, pageLoaded: true);
            return;
          }
          await _checkStalePage();
        },
      ),
    );
  }
}
