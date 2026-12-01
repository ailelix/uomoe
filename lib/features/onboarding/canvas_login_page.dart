import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'optional_features.dart';

/// Canvas sign-in screen used during initial onboarding and after signing out
/// from Settings (spec §6.1).
class CanvasLoginPage extends ConsumerStatefulWidget {
  const CanvasLoginPage({super.key});

  @override
  ConsumerState<CanvasLoginPage> createState() => _CanvasLoginPageState();
}

class _CanvasLoginPageState extends ConsumerState<CanvasLoginPage> {
  bool _isLoading = false;
  bool _cancelled = false;
  Object? _error;

  Future<void> _signIn() async {
    if (_isLoading) return;
    final canvasAuth = ref.read(canvasAuthProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final alreadyOnboarded = ref.read(appSettingsProvider).onboardingCompleted;

    setState(() {
      _isLoading = true;
      _cancelled = false;
      _error = null;
    });

    try {
      final outcome = await canvasAuth.login();
      switch (outcome) {
        case LoginOutcome.cancelled:
          if (mounted) {
            setState(() => _cancelled = true);
          }
        case LoginOutcome.success:
          if (!alreadyOnboarded) {
            if (optionalFeatures.isEmpty) {
              await settingsNotifier.setOnboardingCompleted(true);
            } else if (mounted) {
              context.go('/onboarding/features');
            }
          }
      }
    } on CoreException catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String? _failureMessage(AppLocalizations l10n) {
    if (_cancelled) {
      return l10n.canvasLoginCancelled;
    }
    final error = _error;
    if (error == null) return null;
    return switch (error) {
      NeedsLoginException() => l10n.errorNeedsLogin,
      OfflineException() => l10n.errorOffline,
      ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
        statusCode,
      ),
      ServiceFailureException() => l10n.errorServiceFailure,
      _ => l10n.errorUnknown,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final failureMessage = _failureMessage(l10n);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.routeCanvasLogin),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.school,
                      size: 36,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.canvasLoginTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.canvasLoginDescription,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (failureMessage != null) ...[
                  const SizedBox(height: 24),
                  Card(
                    margin: EdgeInsets.zero,
                    color: colorScheme.errorContainer,
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              failureMessage,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (_isLoading) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.canvasLoginInProgress,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                FilledButton.icon(
                  onPressed: _isLoading ? null : _signIn,
                  icon: Icon(
                    failureMessage != null ? Icons.refresh : Icons.login,
                  ),
                  label: Text(
                    failureMessage != null
                        ? l10n.retry
                        : l10n.canvasLoginButton,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
