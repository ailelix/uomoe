import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/state_views.dart';

class MyBookingsPage extends ConsumerWidget {
  const MyBookingsPage({super.key, this.highlightId});

  final String? highlightId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref
        .watch(rbSessionProvider)
        .whenOrNull(data: (state) => state);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAccountResourceBooker)),
      body: Column(
        children: [
          if (session == SessionState.needsInteractiveLogin)
            NeedsLoginBanner(
              title: l10n.bookingNeedsLoginTitle,
              onSignIn: () => ref.read(rbAuthProvider).login(),
            ),
          Expanded(
            child: EmptyState(
              icon: Icons.event_note_outlined,
              message: l10n.placeholderComingSoon,
            ),
          ),
        ],
      ),
    );
  }
}
