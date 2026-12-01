import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/router.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final navigatorKey = GlobalKey<NavigatorState>();
  final prefs = await SharedPreferences.getInstance();
  final core = await UomoeCore.create(navigatorKey: navigatorKey);

  runApp(
    ProviderScope(
      overrides: [
        rootNavigatorKeyProvider.overrideWithValue(navigatorKey),
        sharedPreferencesProvider.overrideWithValue(prefs),
        uomoeCoreProvider.overrideWithValue(core),
      ],
      child: const UomoeApp(),
    ),
  );
}
