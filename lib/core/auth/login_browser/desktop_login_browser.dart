import 'dart:async';

import 'package:desktop_webview_window/desktop_webview_window.dart';

import '../../common/browser_cookie.dart';
import 'login_browser.dart';

/// [LoginBrowser] backed by `desktop_webview_window` (WebKitGTK) on Linux.
class DesktopLoginBrowser implements LoginBrowser {
  @override
  Future<LoginBrowserResult> run(LoginBrowserRequest request) async {
    await WebviewWindow.clearAll();

    final webview = await WebviewWindow.create(
      configuration: CreateConfiguration(title: request.title),
    );
    if (request.userAgent != null && request.userAgent!.isNotEmpty) {
      await webview.setApplicationNameForUserAgent(' ${request.userAgent}');
    }

    final completer = Completer<LoginBrowserResult>();
    final collected = <String, BrowserCookie>{};
    final targetHosts = {for (final u in request.cookieUrls) u.host};
    var finishing = false;
    var staleRestarts = 0;
    Uri? pendingDoneUrl;

    Future<void> collectCurrentCookies() async {
      if (targetHosts.isEmpty) return;
      try {
        final cookies = await webview.getAllCookies();
        for (final c in cookies) {
          final host = c.domain.startsWith('.') ? c.domain.substring(1) : c.domain;
          final matches = targetHosts.any(
            (target) => target == host || target.endsWith('.$host'),
          );
          if (!matches) continue;
          final key = '${c.domain}|${c.path}|${c.name}';
          collected[key] = BrowserCookie(
            name: c.name,
            value: c.value,
            domain: c.domain,
            path: c.path,
            expires: c.expires,
            secure: c.secure,
            httpOnly: c.httpOnly,
          );
        }
      } catch (_) {
        // Window may already be closing.
      }
    }

    Future<void> collectAllCookieUrls() async {
      for (final cookieUrl in request.cookieUrls) {
        final settled = Completer<void>();
        void listener() {
          final state = webview.navigationState.value;
          final currentUri =
              state.url == null ? null : Uri.tryParse(state.url!);
          if (!state.isLoading &&
              currentUri != null &&
              currentUri.host == cookieUrl.host &&
              !settled.isCompleted) {
            settled.complete();
          }
        }

        webview.navigationState.addListener(listener);
        try {
          await webview.setOnUrlRequestCallback(
            (raw) => Uri.tryParse(raw)?.host == cookieUrl.host,
          );
          final probe = cookieUrl.replace(
            path: '/favicon.ico',
            query: null,
            fragment: null,
          );
          await webview.launch(
            probe.toString(),
            triggerOnUrlRequestEvent: false,
          );
          await settled.future.timeout(const Duration(seconds: 3));
          await collectCurrentCookies();
        } catch (_) {
          // Best-effort probe; keep any cookies already collected on navigation.
        } finally {
          webview.navigationState.removeListener(listener);
        }
      }
    }

    Future<void> finish(Uri finalUrl, {Object? scriptResult}) async {
      if (finishing) return;
      finishing = true;
      try {
        await webview.setOnUrlRequestCallback(null);
        await collectCurrentCookies();
        await collectAllCookieUrls();
        if (!completer.isCompleted) {
          completer.complete(
            LoginBrowserCompleted(
              finalUrl: finalUrl,
              cookies: collected.values.toList(growable: false),
              scriptResult: scriptResult,
            ),
          );
        }
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      } finally {
        try {
          await webview.close();
        } catch (_) {}
      }
    }

    unawaited(
      webview.onClose.then((_) {
        if (!finishing && !completer.isCompleted) {
          completer.complete(const LoginBrowserCancelled());
        }
      }),
    );

    void onNavigationChanged() {
      if (finishing) return;
      final state = webview.navigationState.value;
      final rawUrl = state.url;
      final uri = rawUrl == null ? null : Uri.tryParse(rawUrl);

      if (uri != null && targetHosts.contains(uri.host) && !state.isLoading) {
        unawaited(collectCurrentCookies());
      }

      if (state.isLoading || uri == null) return;

      final doneUri = pendingDoneUrl ?? (request.isDone(uri) ? uri : null);
      if (doneUri != null) {
        pendingDoneUrl = null;
        unawaited(() async {
          Object? scriptResult;
          if (request.completionScript != null) {
            try {
              scriptResult =
                  await webview.evaluateJavaScript(request.completionScript!);
            } catch (_) {}
          }
          await finish(doneUri, scriptResult: scriptResult);
        }());
        return;
      }

      if (staleRestarts < 2) {
        unawaited(() async {
          try {
            final text = await webview.evaluateJavaScript(
              'document.body ? document.body.innerText : ""',
            );
            if (!finishing &&
                text is String &&
                text.contains('Stale Request') &&
                staleRestarts < 2) {
              staleRestarts++;
              await webview.launch(
                request.initialUrl.toString(),
                triggerOnUrlRequestEvent: false,
              );
            }
          } catch (_) {}
        }());
      }
    }

    webview.navigationState.addListener(onNavigationChanged);

    await webview.setOnUrlRequestCallback((rawUrl) {
      if (finishing) return false;
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || !request.isDone(uri)) return true;

      final needsLoadedScript =
          request.completionScript != null && uri.fragment.isEmpty;
      if (needsLoadedScript) {
        pendingDoneUrl = uri;
        return true;
      }
      unawaited(finish(uri));
      return false;
    });

    await webview.launch(
      request.initialUrl.toString(),
      triggerOnUrlRequestEvent: false,
    );

    try {
      return await completer.future;
    } finally {
      webview.navigationState.removeListener(onNavigationChanged);
    }
  }
}
