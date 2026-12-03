import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';

import 'booking_providers.dart';

const double _bookingRowExtent = 132;

class MyBookingsPage extends ConsumerStatefulWidget {
  const MyBookingsPage({super.key, this.highlightId});

  final String? highlightId;

  @override
  ConsumerState<MyBookingsPage> createState() => _MyBookingsPageState();
}

class _MyBookingsPageState extends ConsumerState<MyBookingsPage> {
  final ScrollController _controller = ScrollController();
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
    final index = bookings.indexWhere(
      (booking) => booking.identity == highlightId,
    );
    if (index < 0) return;
    _scrolledHighlight = highlightId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      final target = (index * _bookingRowExtent).clamp(
        0.0,
        _controller.position.maxScrollExtent,
      );
      _controller.animateTo(
        target,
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
            child: Text(l10n.cancel),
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
      await ref.read(rbClientProvider).cancelBooking(
        booking.identity,
        note: trimmed.isEmpty ? null : trimmed,
      );
      if (!mounted) return;
      ref.invalidate(myBookingsProvider);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.bookingCancelled)),
      );
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        ServerRejectedException(:final message) when message.isNotEmpty =>
          message,
        OfflineException() => l10n.errorOffline,
        _ => l10n.bookingGenericError,
      };
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(message)),
      );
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
      appBar: AppBar(title: Text(l10n.bookingMyBookings)),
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
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    controller: _controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemExtent: _bookingRowExtent,
                    padding: const EdgeInsets.all(12),
                    itemCount: bookings.length,
                    itemBuilder: (context, index) {
                      final booking = bookings[index];
                      return _BookingTile(
                        booking: booking,
                        highlighted:
                            booking.identity == widget.highlightId,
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
    final colorScheme = theme.colorScheme;
    final rooms = booking.resources
        .map((resource) => resource.name)
        .where((name) => name.isNotEmpty)
        .join(', ');
    final date = DateFormat.yMMMd(
      l10n.localeName,
    ).format(toLondonWallClock(booking.start));
    final time = '${_clock(booking.start)}–${_clock(booking.end)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: highlighted
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    rooms.isEmpty ? booking.name : rooms,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (booking.canCancel)
                  cancelling
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          onPressed: onCancel,
                          child: Text(l10n.bookingCancelConfirm),
                        ),
              ],
            ),
            Text('$date · $time', style: theme.textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              booking.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    booking.reference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  booking.status,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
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
