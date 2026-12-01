import 'package:material_ui/material_ui.dart';

import 'core/uomoe_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final navigatorKey = GlobalKey<NavigatorState>();
  final core = await UomoeCore.create(navigatorKey: navigatorKey);
  runApp(UomoeApp(navigatorKey: navigatorKey, core: core));
}

class UomoeApp extends StatelessWidget {
  const UomoeApp({super.key, this.navigatorKey, this.core});

  final GlobalKey<NavigatorState>? navigatorKey;
  final UomoeCore? core;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'uomoe',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF660099)),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('uomoe')),
      body: const Center(child: Text('uomoe')),
    );
  }
}
