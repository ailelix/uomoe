import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/settings/rb_credentials_dialog.dart';

/// Opens the dialog and, like the settings page, rebuilds as soon as it
/// returns — while the dialog is still animating out.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  RbCredentials? _result;
  var _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          FilledButton(
            onPressed: () async {
              final credentials = await showRbCredentialsDialog(context);
              setState(() {
                _result = credentials;
                _busy = true;
              });
            },
            child: const Text('open'),
          ),
          Text('busy: $_busy, user: ${_result?.username}'),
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

  testWidgets('signing in closes the dialog cleanly and returns the input', (
    tester,
  ) async {
    await pumpHost(tester);

    await tester.enterText(find.byType(TextField).at(0), ' student ');
    await tester.enterText(find.byType(TextField).at(1), 'secret');
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('busy: true, user: student'), findsOneWidget);
  });

  testWidgets('cancelling closes the dialog cleanly and returns null', (
    tester,
  ) async {
    await pumpHost(tester);

    await tester.enterText(find.byType(TextField).at(0), 'student');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('busy: true, user: null'), findsOneWidget);
  });
}
