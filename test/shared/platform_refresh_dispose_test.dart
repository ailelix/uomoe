import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/shared/platform_refresh.dart';

void main() {
  testWidgets('PlatformRefresh registers on mount and unregisters on dispose '
      'without touching ref after unmount', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/todo',
      routes: [
        GoRoute(
          path: '/todo',
          builder: (context, state) => PlatformRefresh(
            onRefresh: () async {},
            child: ListView(children: const [Text('content')]),
          ),
        ),
        GoRoute(
          path: '/other',
          builder: (context, state) => const Text('other'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    expect(
      container.read(refreshRegistryProvider).callbacksFor('todo'),
      hasLength(1),
    );

    router.go('/other');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      container.read(refreshRegistryProvider).callbacksFor('todo'),
      isEmpty,
    );
  });
}
