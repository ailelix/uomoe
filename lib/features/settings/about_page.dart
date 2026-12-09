import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/app_info.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/update/release_info.dart';
import 'package:uomoe/core/update/update_policy.dart';
import 'package:uomoe/features/update/release_notes_html.dart';
import 'package:uomoe/features/update/update_checker.dart';
import 'package:uomoe/features/update/update_dialog.dart';
import 'package:uomoe/features/update/update_providers.dart';
import 'package:uomoe/shared/app_logo.dart';

/// About page (spec §6.8): logo, version, update check, current release notes,
/// source repository link, and developers grid.
class AboutPage extends ConsumerStatefulWidget {
  const AboutPage({super.key});

  @override
  ConsumerState<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends ConsumerState<AboutPage> {
  bool _checking = false;

  Future<void> _checkForUpdates() async {
    if (_checking) return;
    setState(() => _checking = true);
    final outcome = await checkForUpdate(
      client: ref.read(githubReleaseClientProvider),
      current: currentAppSemver,
      settings: ref.read(appSettingsProvider),
      trigger: UpdateCheckTrigger.manual,
    );
    if (!mounted) return;
    setState(() => _checking = false);

    final l10n = AppLocalizations.of(context)!;
    switch (outcome) {
      case UpdateAvailable(:final release):
        unawaited(showUpdateDialog(context, ref, release));
      case UpToDate():
      case UpdateSuppressed():
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.updateUpToDate)));
      case UpdateCheckFailed():
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.updateCheckFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notesAsync = ref.watch(currentReleaseNotesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.routeAbout)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppLogo()),
                  const SizedBox(height: 16),
                  Text(
                    l10n.appTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.settingsVersion} $appVersion',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: FilledButton.tonal(
                      onPressed: _checking ? null : _checkForUpdates,
                      child: _checking
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(l10n.aboutCheckForUpdates),
                              ],
                            )
                          : Text(l10n.aboutCheckForUpdates),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      l10n.aboutDescription,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.code),
                    title: Text(l10n.aboutSourceCode),
                    subtitle: Text(
                      '${appRepositoryUrl.host}${appRepositoryUrl.path}',
                    ),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () => unawaited(
                      openExternalHttpUrl(appRepositoryUrl),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Text(
                      l10n.aboutReleaseNotes,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  _ReleaseNotesSection(notesAsync: notesAsync),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Text(
                      l10n.aboutDevelopers,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.9,
                      children: [
                        for (final developer in appDevelopers)
                          _DeveloperTile(developer: developer),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseNotesSection extends StatelessWidget {
  const _ReleaseNotesSection({required this.notesAsync});

  final AsyncValue<ReleaseInfo?> notesAsync;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: notesAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        ),
        error: (_, _) => _ReleaseNotesUnavailable(l10n: l10n),
        data: (release) {
          if (release == null) {
            return _ReleaseNotesUnavailable(l10n: l10n);
          }
          if (release.bodyHtml.trim().isEmpty) {
            return Text(
              l10n.updateDialogNoNotes,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            );
          }
          return ReleaseNotesHtml(html: release.bodyHtml);
        },
      ),
    );
  }
}

class _ReleaseNotesUnavailable extends StatelessWidget {
  const _ReleaseNotesUnavailable({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allReleasesUri = appRepositoryUrl.replace(
      path: '${appRepositoryUrl.path}/releases',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.aboutReleaseNotesUnavailable,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () => unawaited(openExternalHttpUrl(allReleasesUri)),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(l10n.updateDialogAllReleases),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }
}

class _DeveloperTile extends StatelessWidget {
  const _DeveloperTile({required this.developer});

  final AppDeveloper developer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundImage: AssetImage(developer.avatarAsset),
        ),
        const SizedBox(height: 8),
        Text(
          developer.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}
