import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_info.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/settings/settings_providers.dart';
import '../../core/update/release_info.dart';
import '../../core/update/update_policy.dart';
import 'apk_update_controller.dart';
import 'update_providers.dart';

enum _UpdateDialogDismissAction { skip, dismiss, openedDownload }

/// Shows the update release-notes dialog and handles skip/dismiss/download
/// actions.
Future<void> showUpdateDialog(
  BuildContext context,
  WidgetRef ref,
  ReleaseInfo release,
) async {
  final settingsNotifier = ref.read(appSettingsProvider.notifier);
  final action = await showDialog<_UpdateDialogDismissAction>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => _UpdateDialog(release: release),
  );

  if (action == _UpdateDialogDismissAction.skip) {
    final version = release.version?.toString();
    if (version != null) {
      await settingsNotifier.setUpdateSkippedVersion(version);
    }
  } else if (action == _UpdateDialogDismissAction.dismiss || action == null) {
    await settingsNotifier.setUpdateDismissedDate(localDateKey(DateTime.now()));
  }
}

class _UpdateDialog extends ConsumerStatefulWidget {
  const _UpdateDialog({required this.release});

  final ReleaseInfo release;

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog>
    with WidgetsBindingObserver {
  ApkUpdateController? _controller;
  ApkUpdateState _state = const ApkUpdateIdle();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        defaultTargetPlatform == TargetPlatform.android &&
        _controller != null) {
      unawaited(_controller!.onResumed());
    }
  }

  ApkUpdateController _ensureController() {
    final existing = _controller;
    if (existing != null) return existing;
    final created = ref.read(apkUpdateControllerProvider);
    created.addListener(_onControllerChanged);
    _controller = created;
    _state = created.value;
    return created;
  }

  void _onControllerChanged() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    setState(() => _state = controller.value);
  }

  Future<void> _openExternalUri(Uri uri) async {
    if (uri.scheme != 'http' && uri.scheme != 'https') return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Best-effort external browser launch.
    }
  }

  Future<bool> _openExternalUrlString(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    await _openExternalUri(uri);
    return true;
  }

  Map<String, String>? _linkStyle(dom.Element element, Color primary) {
    if (element.localName != 'a') return null;
    final hex = primary.toARGB32().toRadixString(16).padLeft(8, '0');
    return {'color': '#${hex.substring(2)}', 'text-decoration': 'underline'};
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final versionLabel =
        widget.release.version?.toString() ?? widget.release.tagName;
    final isBusy =
        _state is ApkUpdateDownloading ||
        _state is ApkUpdateVerifying ||
        _state is ApkUpdateInstalling;

    return PopScope(
      canPop: !isBusy,
      child: AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.updateDialogTitle(versionLabel)),
            const SizedBox(height: 4),
            Text(
              l10n.updateDialogCurrentVersion(currentAppSemver.toString()),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: _buildBody(context, l10n, theme, _state),
        ),
        actions: _buildActions(context, l10n, _state),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ApkUpdateState state,
  ) {
    switch (state) {
      case ApkUpdateIdle():
        final hasNotes = widget.release.bodyHtml.trim().isNotEmpty;
        final allReleasesUri = appRepositoryUrl.replace(
          path: '${appRepositoryUrl.path}/releases',
        );
        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasNotes)
                  SelectionArea(
                    child: HtmlWidget(
                      widget.release.bodyHtml,
                      textStyle: theme.textTheme.bodyMedium,
                      customStylesBuilder: (element) =>
                          _linkStyle(element, theme.colorScheme.primary),
                      onTapUrl: _openExternalUrlString,
                    ),
                  )
                else
                  Text(
                    l10n.updateDialogNoNotes,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => unawaited(_openExternalUri(allReleasesUri)),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(l10n.updateDialogAllReleases),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        );
      case ApkUpdateDownloading(:final received, :final total):
        final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 12),
            Text(
              l10n.updateDownloading(_formatBytes(received), _formatBytes(total)),
              style: theme.textTheme.bodyMedium,
            ),
          ],
        );
      case ApkUpdateVerifying():
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(l10n.updateVerifying, style: theme.textTheme.bodyMedium),
          ],
        );
      case ApkUpdateNeedsPermission():
        return Text(
          l10n.updateNeedsPermission,
          style: theme.textTheme.bodyMedium,
        );
      case ApkUpdateInstalling():
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(l10n.updateInstalling, style: theme.textTheme.bodyMedium),
          ],
        );
      case ApkUpdateFailed(:final reason):
        return Text(
          _failureMessage(l10n, reason),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
          ),
        );
    }
  }

  List<Widget> _buildActions(
    BuildContext context,
    AppLocalizations l10n,
    ApkUpdateState state,
  ) {
    switch (state) {
      case ApkUpdateIdle():
        final isAndroid = defaultTargetPlatform == TargetPlatform.android;
        return [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_UpdateDialogDismissAction.skip),
            child: Text(l10n.updateSkipVersion),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_UpdateDialogDismissAction.dismiss),
            child: Text(l10n.updateClose),
          ),
          FilledButton(
            onPressed: () {
              if (isAndroid) {
                final controller = _ensureController();
                unawaited(controller.start(widget.release));
              } else {
                unawaited(_openExternalUri(widget.release.htmlUrl));
                Navigator.of(
                  context,
                ).pop(_UpdateDialogDismissAction.openedDownload);
              }
            },
            child: Text(
              isAndroid ? l10n.updateInstall : l10n.updateOpenDownloadPage,
            ),
          ),
        ];
      case ApkUpdateDownloading():
        return [
          TextButton(
            onPressed: () => _controller?.cancel(),
            child: Text(l10n.updateCancel),
          ),
        ];
      case ApkUpdateVerifying():
      case ApkUpdateInstalling():
        return const [];
      case ApkUpdateNeedsPermission():
        return [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_UpdateDialogDismissAction.dismiss),
            child: Text(l10n.updateClose),
          ),
          FilledButton(
            onPressed: () => unawaited(_ensureController().openInstallSettings()),
            child: Text(l10n.updateOpenSettings),
          ),
        ];
      case ApkUpdateFailed():
        return [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_UpdateDialogDismissAction.dismiss),
            child: Text(l10n.updateClose),
          ),
          TextButton(
            onPressed: () => unawaited(_openExternalUri(widget.release.htmlUrl)),
            child: Text(l10n.updateOpenDownloadPage),
          ),
          FilledButton(
            onPressed: () =>
                unawaited(_ensureController().start(widget.release)),
            child: Text(l10n.updateRetry),
          ),
        ];
    }
  }

  static String _failureMessage(
    AppLocalizations l10n,
    ApkUpdateFailure reason,
  ) {
    switch (reason) {
      case ApkUpdateFailure.noAsset:
        return l10n.updateFailedNoAsset;
      case ApkUpdateFailure.network:
        return l10n.updateFailedNetwork;
      case ApkUpdateFailure.checksumUnavailable:
      case ApkUpdateFailure.checksumMismatch:
        return l10n.updateFailedChecksum;
      case ApkUpdateFailure.installFailed:
        return l10n.updateFailedInstall;
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
