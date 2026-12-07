import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/video/video_routes.dart';
import 'package:uomoe/features/webview/web_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a resolved [LinkTarget] in the appropriate destination:
/// - [AppRoute]: pushes the route with `go_router`.
/// - [CanvasWeb]: requests a one-shot authenticated session URL from
///   `CanvasClient.webSession` and pushes `/web` with the resulting [Uri] as
///   `extra`.
/// - [InAppWeb]: pushes `/web` with the original third-party URL unchanged.
/// - [ExternalBrowser]: launches the system handler (`mailto:`, `tel:`, …).
/// - [Ignored]: does nothing.
///
/// [moduleItem] marks a web page opened from a course module so it shows
/// Previous / Next; [replace] swaps it in for the current page instead of
/// stacking it on top (module navigation does this so Back does not walk
/// through every visited item).
///
/// Any failure displays a localized [SnackBar] without logging secrets.
Future<void> openLinkTarget(
  BuildContext context,
  WidgetRef ref,
  LinkTarget target, {
  ({int courseId, int moduleItemId})? moduleItem,
  bool replace = false,
}) async {
  void openWeb(Uri url) {
    final request = WebPageRequest(url, moduleItem: moduleItem);
    if (replace) {
      context.pushReplacement('/web', extra: request);
    } else {
      unawaited(context.push('/web', extra: request));
    }
  }

  switch (target) {
    case Ignored():
      return;

    case AppRoute(:final location):
      unawaited(
        context.push(
          branchAwareVideoLocation(
            location,
            branchRoot: videoBranchRootOf(context),
          ),
        ),
      );
      return;

    case CanvasWeb(:final url):
      try {
        final authenticatedUrl = await ref
            .read(canvasClientProvider)
            .webSession
            .authenticatedUrl(url);
        if (!context.mounted) return;
        openWeb(authenticatedUrl);
      } catch (error) {
        if (!context.mounted) return;
        _showLinkError(context, error);
      }
      return;

    case InAppWeb(:final url):
      openWeb(url);
      return;

    case ExternalBrowser(:final url):
      try {
        final launched = await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && context.mounted) {
          _showSnackBarMessage(
            context,
            AppLocalizations.of(context)!.errorOpenLink,
          );
        }
      } catch (error) {
        if (!context.mounted) return;
        _showLinkError(context, error);
      }
      return;
  }
}

void _showLinkError(BuildContext context, Object error) {
  final l10n = AppLocalizations.of(context)!;
  final message = switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) =>
      l10n.errorServerRejected(statusCode),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorOpenLink,
  };
  _showSnackBarMessage(context, message);
}

void _showSnackBarMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
