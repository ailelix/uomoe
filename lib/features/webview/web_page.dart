import 'dart:async';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:url_launcher/url_launcher.dart';

bool _isHttpOrHttps(Uri? uri) =>
    uri != null &&
    (uri.scheme.toLowerCase() == 'http' ||
        uri.scheme.toLowerCase() == 'https') &&
    uri.host.isNotEmpty;

/// What `/web` opens: [url], and the course module item it belongs to when
/// opened from a module, so the page can offer Previous / Next like native
/// module items do.
class WebPageRequest {
  const WebPageRequest(this.url, {this.moduleItem});

  final Uri url;
  final ({int courseId, int moduleItemId})? moduleItem;
}

/// In-app web viewer registered at `/web`.
///
/// - On Android, iOS, macOS, and Windows: renders a full-screen `InAppWebView`
///   with an AppBar providing page title, refresh, "open in external browser",
///   and close actions.
/// - On Linux: opens a separate `desktop_webview_window` (`WebviewWindow`,
///   ADR 0004) and displays a lightweight "Opened in a separate window" page
///   with a Close action. Closing the page closes the window and vice versa.
class WebPage extends StatefulWidget {
  const WebPage({
    super.key,
    required this.url,
    this.title,
    this.bottomBar,
  });

  final Uri? url;
  final String? title;

  /// Shown under the web content, e.g. module Previous / Next.
  final Widget? bottomBar;

  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {
  InAppWebViewController? _inAppController;
  Webview? _desktopWebview;
  VoidCallback? _desktopNavListener;

  String? _pageTitle;
  Uri? _currentUrl;
  double _progress = 0;

  bool _desktopStarted = false;
  bool _desktopOpening = false;
  bool _closed = false;
  Object? _desktopError;

  bool get _useDesktopWindow =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  @override
  void initState() {
    super.initState();
    _pageTitle = widget.title;
    _currentUrl = _isHttpOrHttps(widget.url) ? widget.url : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_useDesktopWindow && !_desktopStarted && _isHttpOrHttps(widget.url)) {
      _desktopStarted = true;
      unawaited(_openDesktopWindow(widget.url!));
    }
  }

  @override
  void dispose() {
    _closed = true;
    _closeDesktopWindowSilently();
    super.dispose();
  }

  void _closeDesktopWindowSilently() {
    final webview = _desktopWebview;
    final listener = _desktopNavListener;
    _desktopWebview = null;
    _desktopNavListener = null;
    if (webview != null) {
      if (listener != null) {
        webview.navigationState.removeListener(listener);
      }
      unawaited(webview.close().catchError((_) {}));
    }
  }

  Future<void> _openDesktopWindow(Uri url) async {
    final l10n = AppLocalizations.of(context)!;
    final windowTitle = widget.title ?? l10n.routeWeb;

    setState(() {
      _desktopOpening = true;
      _desktopError = null;
    });

    try {
      final webview = await WebviewWindow.create(
        configuration: CreateConfiguration(title: windowTitle),
      );
      if (!mounted || _closed) {
        await webview.close().catchError((_) {});
        return;
      }

      _desktopWebview = webview;

      void onNavChanged() {
        final state = webview.navigationState.value;
        final nextUrl = state.url != null ? Uri.tryParse(state.url!) : null;
        if (_isHttpOrHttps(nextUrl)) {
          _currentUrl = nextUrl;
        }
        final nextTitle = state.title?.trim();
        if (mounted && nextTitle != null && nextTitle.isNotEmpty) {
          setState(() => _pageTitle = nextTitle);
        }
      }

      _desktopNavListener = onNavChanged;
      webview.navigationState.addListener(onNavChanged);

      await webview.setOnUrlRequestCallback((rawUrl) {
        final uri = Uri.tryParse(rawUrl);
        if (uri == null) return false;
        final scheme = uri.scheme.toLowerCase();
        if (scheme == 'http' || scheme == 'https' || scheme == 'about') {
          return true;
        }
        if (scheme == 'mailto') {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
          return false;
        }
        return false;
      });

      unawaited(
        webview.onClose.then((_) {
          final listener = _desktopNavListener;
          if (listener != null) {
            webview.navigationState.removeListener(listener);
          }
          if (_desktopWebview == webview) {
            _desktopWebview = null;
            _desktopNavListener = null;
          }
          if (!_closed && mounted) {
            _closed = true;
            _popRoute();
          }
        }),
      );

      await webview.launch(
        url.toString(),
        triggerOnUrlRequestEvent: false,
      );
      if (mounted) {
        setState(() => _desktopOpening = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _desktopOpening = false;
          _desktopError = error;
        });
      }
    }
  }

  void _popRoute() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else if (GoRouter.maybeOf(context) != null) {
      context.go('/todo');
    }
  }

  void _handleClose() {
    _closed = true;
    _closeDesktopWindowSilently();
    _popRoute();
  }

  Future<void> _openInExternalBrowser() async {
    final target = _currentUrl ?? widget.url;
    if (!_isHttpOrHttps(target)) return;
    try {
      final launched = await launchUrl(
        target!,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showErrorSnackBar(AppLocalizations.of(context)!.errorOpenLink);
      }
    } catch (_) {
      if (mounted) {
        _showErrorSnackBar(AppLocalizations.of(context)!.errorOpenLink);
      }
    }
  }

  Widget? get _bottomBar {
    final bar = widget.bottomBar;
    return bar == null ? null : SafeArea(top: false, child: bar);
  }

  void _showErrorSnackBar(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final initialUrl = widget.url;

    if (!_isHttpOrHttps(initialUrl)) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.close,
            onPressed: _handleClose,
          ),
          title: Text(widget.title ?? l10n.routeWeb),
        ),
        body: EmptyState(
          icon: Icons.link_off,
          message: l10n.errorOpenLink,
        ),
      );
    }

    if (_useDesktopWindow) {
      return _buildDesktopScaffold(context, l10n, initialUrl!);
    }

    return _buildInAppScaffold(context, l10n, initialUrl!);
  }

  Widget _buildDesktopScaffold(
    BuildContext context,
    AppLocalizations l10n,
    Uri initialUrl,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = _pageTitle?.isNotEmpty == true ? _pageTitle! : l10n.routeWeb;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.close,
          onPressed: _handleClose,
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: l10n.openInBrowser,
            onPressed: _openInExternalBrowser,
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar,
      body: _desktopError != null
          ? ErrorState(
              error: _desktopError!,
              onRetry: () => unawaited(_openDesktopWindow(initialUrl)),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_desktopOpening)
                      const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(),
                      )
                    else
                      Icon(
                        Icons.open_in_new,
                        size: 48,
                        color: colorScheme.primary,
                      ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.webOpenedInSeparateWindow,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.tonal(
                      onPressed: _handleClose,
                      child: Text(l10n.close),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildInAppScaffold(
    BuildContext context,
    AppLocalizations l10n,
    Uri initialUrl,
  ) {
    final title = _pageTitle?.isNotEmpty == true ? _pageTitle! : l10n.routeWeb;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.close,
          onPressed: _handleClose,
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.webRefresh,
            onPressed: () => unawaited(_inAppController?.reload()),
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: l10n.openInBrowser,
            onPressed: _openInExternalBrowser,
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar,
      body: Column(
        children: [
          if (_progress > 0 && _progress < 1)
            LinearProgressIndicator(value: _progress, minHeight: 2),
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri.uri(initialUrl)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
              ),
              onWebViewCreated: (controller) => _inAppController = controller,
              onTitleChanged: (controller, title) {
                final trimmed = title?.trim();
                if (mounted && trimmed != null && trimmed.isNotEmpty) {
                  setState(() => _pageTitle = trimmed);
                }
              },
              onProgressChanged: (controller, progress) {
                if (mounted) {
                  setState(() => _progress = progress / 100.0);
                }
              },
              onLoadStart: (controller, webUri) {
                final uri = webUri?.uriValue;
                if (_isHttpOrHttps(uri)) {
                  _currentUrl = uri;
                }
              },
              onUpdateVisitedHistory: (controller, webUri, _) {
                final uri = webUri?.uriValue;
                if (_isHttpOrHttps(uri)) {
                  _currentUrl = uri;
                }
              },
              shouldOverrideUrlLoading: (controller, navigationAction) async {
                final uri = navigationAction.request.url?.uriValue;
                if (uri == null) return NavigationActionPolicy.CANCEL;
                final scheme = uri.scheme.toLowerCase();
                if (scheme == 'http' ||
                    scheme == 'https' ||
                    scheme == 'about') {
                  return NavigationActionPolicy.ALLOW;
                }
                if (scheme == 'mailto') {
                  unawaited(
                    launchUrl(uri, mode: LaunchMode.externalApplication),
                  );
                  return NavigationActionPolicy.CANCEL;
                }
                return NavigationActionPolicy.CANCEL;
              },
            ),
          ),
        ],
      ),
    );
  }
}
