import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/app.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/router.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';

void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'assets/fonts/NotoSans/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const [notoSansFontFamily], license);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // VAAPI hardware decoding renders black frames for 1080p H.264 on some
  // Linux GPU setups (seen on AMD + NVIDIA hybrid laptops), so Linux uses
  // FFmpeg software decoding. Other platforms keep fvp's defaults.
  fvp.registerWith(
    options: !kIsWeb && Platform.isLinux
        ? {
            'video.decoders': ['FFmpeg'],
          }
        : null,
  );
  _registerFontLicenses();
  final isDesktop =
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSizeBytes = isDesktop ? 512 << 20 : 256 << 20;
  imageCache.maximumSize = isDesktop ? 2000 : 1000;

  final navigatorKey = GlobalKey<NavigatorState>();
  final prefs = await SharedPreferences.getInstance();
  final core = await UomoeCore.create(navigatorKey: navigatorKey);
  final dynamicColors = await loadDynamicColorSchemes();

  runApp(
    ProviderScope(
      overrides: [
        rootNavigatorKeyProvider.overrideWithValue(navigatorKey),
        sharedPreferencesProvider.overrideWithValue(prefs),
        uomoeCoreProvider.overrideWithValue(core),
        dynamicColorSchemesProvider.overrideWithValue(dynamicColors),
      ],
      child: const UomoeApp(),
    ),
  );
}
