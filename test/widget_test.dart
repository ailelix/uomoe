import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  testWidgets('App starts and shows the shell when onboarded and signed in', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'disclaimer.acceptedVersion': currentDisclaimerVersion,
      'onboarding.completed': true,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          canvasSessionProvider.overrideWithValue(
            const AsyncData(SessionState.signedIn),
          ),
        ],
        child: const UomoeApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Todo'), findsWidgets);
  });
}
