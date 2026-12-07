import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/booking/cancel_booking_dialog.dart';

/// Opens the dialog and rebuilds as soon as it returns, while the dialog is
/// still animating out — like the bookings page does.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String _outcome = 'none';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          FilledButton(
            onPressed: () async {
              final result = await showCancelBookingDialog(context);
              setState(() {
                _outcome = result == null ? 'kept' : 'cancel "${result.note}"';
              });
            },
            child: const Text('open'),
          ),
          Text(_outcome),
        ],
      ),
    );
  }
}

void main() {
  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _Host(),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('keeping the booking closes the dialog cleanly', (tester) async {
    await pumpHost(tester);

    await tester.enterText(find.byType(TextField), 'clash');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('cancelling returns the trimmed reason', (tester) async {
    await pumpHost(tester);

    await tester.enterText(find.byType(TextField), '  clash  ');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('cancel "clash"'), findsOneWidget);
  });

  testWidgets('a blank reason is sent as none', (tester) async {
    await pumpHost(tester);

    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(find.text('cancel "null"'), findsOneWidget);
  });
}
