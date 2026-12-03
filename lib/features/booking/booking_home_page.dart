import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';

import 'booking_providers.dart';
import 'rb_html.dart';

class BookingHomePage extends ConsumerWidget {
  const BookingHomePage({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(bookingTypesProvider);
    await ref.read(bookingTypesProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref
        .watch(rbSessionProvider)
        .whenOrNull(data: (state) => state);
    final types = ref.watch(bookingTypesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navBooking),
        actions: [
          IconButton(
            tooltip: l10n.bookingMyBookings,
            icon: const Icon(Icons.event_note_outlined),
            onPressed: () => context.go('/booking/mine'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (session == SessionState.needsInteractiveLogin)
            NeedsLoginBanner(
              title: l10n.bookingNeedsLoginTitle,
              onSignIn: () => ref.read(rbAuthProvider).login(),
            ),
          Expanded(
            child: AsyncValueView<List<BookingType>>(
              value: types,
              onSignIn: () => ref.read(rbAuthProvider).login(),
              onRetry: () => _refresh(ref),
              data: (types) => RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: types.length,
                  itemBuilder: (context, index) =>
                      _BookingTypeCard(type: types[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingTypeCard extends StatelessWidget {
  const _BookingTypeCard({required this.type});

  final BookingType type;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final imageUri = type.imageUri;
    final message = type.tileMessage;
    final disabled = type.mode != 0
        ? (type.disabledModeMessage ?? l10n.bookingTypeUnavailable)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/booking/types/${type.identity}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUri == null
                    ? Icon(
                        Icons.event_seat,
                        color: colorScheme.onSurfaceVariant,
                      )
                    : Image.network(
                        imageUri,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.event_seat,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.name, style: theme.textTheme.titleMedium),
                    if (message != null) ...[
                      const SizedBox(height: 6),
                      RbHtml(html: message),
                    ],
                    if (disabled != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        disabled,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
