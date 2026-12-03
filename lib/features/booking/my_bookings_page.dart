import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

import 'booking_providers.dart';

class MyBookingsPage extends ConsumerStatefulWidget {
  const MyBookingsPage({super.key, this.highlightId});

  final String? highlightId;

  @override
  ConsumerState<MyBookingsPage> createState() => _MyBookingsPageState();
}

class _MyBookingsPageState extends ConsumerState<MyBookingsPage> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _highlightKey = GlobalKey();
  String? _scrolledHighlight;
  String? _cancellingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(myBookingsProvider);
    });
  }

  @override
  void didUpdateWidget(MyBookingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightId != widget.highlightId &&
        widget.highlightId != null) {
      _scrolledHighlight = null;
      ref.invalidate(myBookingsProvider);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(myBookingsProvider);
    await ref.read(myBookingsProvider.future);
  }

  void _scrollToHighlight(List<Booking> bookings) {
    final highlightId = widget.highlightId;
    if (highlightId == null || _scrolledHighlight == highlightId) return;
    if (!bookings.any((booking) => booking.identity == highlightId)) return;
    _scrolledHighlight = highlightId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _highlightKey.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.3,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _cancel(Booking booking) async {
    final l10n = AppLocalizations.of(context)!;
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.bookingCancelTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.bookingCancelBody),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              decoration: InputDecoration(
                labelText: l10n.bookingCancelReason,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.bookingKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.bookingCancelConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      note.dispose();
      return;
    }

    setState(() => _cancellingId = booking.identity);
    try {
      final trimmed = note.text.trim();
      await ref
          .read(rbClientProvider)
          .cancelBooking(
            booking.identity,
            note: trimmed.isEmpty ? null : trimmed,
          );
      if (!mounted) return;
      ref.invalidate(myBookingsProvider);
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l10n.bookingCancelled)));
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        ServerRejectedException(:final message) when message.isNotEmpty =>
          message,
        OfflineException() => l10n.errorOffline,
        _ => l10n.bookingCancelFailed,
      };
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    } finally {
      note.dispose();
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref
        .watch(rbSessionProvider)
        .whenOrNull(data: (state) => state);
    final bookings = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.bookingMyBookings),
        actions: [RefreshButton(onRefresh: _refresh)],
      ),
      body: Column(
        children: [
          if (session == SessionState.needsInteractiveLogin)
            NeedsLoginBanner(
              title: l10n.bookingNeedsLoginTitle,
              onSignIn: () => ref.read(rbAuthProvider).login(),
            ),
          Expanded(
            child: AsyncValueView<List<Booking>>(
              value: bookings,
              onSignIn: () => ref.read(rbAuthProvider).login(),
              onRetry: _refresh,
              data: (bookings) {
                _scrollToHighlight(bookings);
                if (bookings.isEmpty) {
                  return EmptyState(
                    icon: Icons.event_busy_outlined,
                    message: l10n.bookingNoBookings,
                  );
                }
                return PlatformRefresh(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    controller: _controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: bookings.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final booking = bookings[index];
                      final highlighted =
                          booking.identity == widget.highlightId;
                      return _BookingTile(
                        key: highlighted ? _highlightKey : null,
                        booking: booking,
                        highlighted: highlighted,
                        cancelling: _cancellingId == booking.identity,
                        onCancel: _cancellingId == null
                            ? () => _cancel(booking)
                            : null,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({
    super.key,
    required this.booking,
    required this.highlighted,
    required this.cancelling,
    required this.onCancel,
  });

  final Booking booking;
  final bool highlighted;
  final bool cancelling;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rooms = booking.resources
        .map((resource) => resource.name)
        .where((name) => name.isNotEmpty)
        .join(', ');
    final wall = toLondonWallClock(booking.start);
    final time = '${_clock(booking.start)}–${_clock(booking.end)}';
    final accepted = booking.status.toLowerCase() == 'accepted';
    final onCard = highlighted ? scheme.onPrimaryContainer : scheme.onSurface;
    final onCardMuted = highlighted
        ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
        : scheme.onSurfaceVariant;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: highlighted ? scheme.primaryContainer : scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Calendar-style date block.
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: highlighted
                    ? scheme.primary
                    : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    DateFormat.MMM(l10n.localeName).format(wall),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: highlighted
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '${wall.day}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: highlighted ? scheme.onPrimary : scheme.onSurface,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    DateFormat.E(l10n.localeName).format(wall),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: highlighted
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        time,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: onCard,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!accepted) ...[
                        const SizedBox(width: 8),
                        _StatusChip(label: booking.status),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rooms.isEmpty ? booking.name : rooms,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: onCard),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (rooms.isNotEmpty && booking.name.isNotEmpty)
                        booking.name,
                      booking.reference,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: onCardMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (booking.canCancel)
              SizedBox(
                width: 48,
                height: 48,
                child: cancelling
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        tooltip: l10n.bookingCancelConfirm,
                        onPressed: onCancel,
                        color: onCardMuted,
                        icon: const Icon(Icons.event_busy_outlined),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onTertiaryContainer,
          ),
        ),
      ),
    );
  }
}

String _clock(DateTime instant) {
  final wall = toLondonWallClock(instant);
  return '${wall.hour.toString().padLeft(2, '0')}:'
      '${wall.minute.toString().padLeft(2, '0')}';
}
