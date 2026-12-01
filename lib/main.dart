import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const UomoeApp());
}

class UomoeApp extends StatelessWidget {
  const UomoeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
