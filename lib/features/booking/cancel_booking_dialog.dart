import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';

/// Confirms cancelling a booking. Null when the student keeps it; otherwise
/// the optional reason they typed (null when left blank).
Future<({String? note})?> showCancelBookingDialog(BuildContext context) {
  return showDialog<({String? note})>(
    context: context,
    builder: (_) => const _CancelBookingDialog(),
  );
}

/// Owns its text controller: `showDialog` returns while the dialog is still
/// animating out, so the caller must not dispose it.
class _CancelBookingDialog extends StatefulWidget {
  const _CancelBookingDialog();

  @override
  State<_CancelBookingDialog> createState() => _CancelBookingDialogState();
}

class _CancelBookingDialogState extends State<_CancelBookingDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.bookingCancelTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.bookingCancelBody),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: InputDecoration(
              labelText: l10n.bookingCancelReason,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.bookingKeep),
        ),
        FilledButton(
          onPressed: () {
            final trimmed = _note.text.trim();
            Navigator.of(context).pop((note: trimmed.isEmpty ? null : trimmed));
          },
          child: Text(l10n.bookingCancelConfirm),
        ),
      ],
    );
  }
}
