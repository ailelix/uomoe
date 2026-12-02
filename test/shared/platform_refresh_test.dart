import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/shared/platform_refresh.dart';

void main() {
  group('isDesktopRefreshPlatform', () {
    test('desktop targets use refresh buttons and shortcuts', () {
      for (final platform in [
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(isDesktopRefreshPlatform(platform: platform), isTrue);
      }
    });

    test('mobile and web keep pull-to-refresh', () {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.fuchsia,
      ]) {
        expect(isDesktopRefreshPlatform(platform: platform), isFalse);
      }
      expect(
        isDesktopRefreshPlatform(platform: TargetPlatform.linux, isWeb: true),
        isFalse,
      );
    });
  });

  group('refreshBranchForLocation', () {
    test('uses the first path segment as the branch scope', () {
      expect(refreshBranchForLocation('/courses/42/modules'), 'courses');
      expect(refreshBranchForLocation('/messages/conversations/1'), 'messages');
      expect(refreshBranchForLocation('/todo'), 'todo');
      expect(refreshBranchForLocation('/'), '');
    });
  });

  group('RefreshRegistry', () {
    late ProviderContainer container;
    late RefreshRegistry registry;

    setUp(() {
      container = ProviderContainer();
      registry = container.read(refreshRegistryProvider.notifier);
    });

    tearDown(() => container.dispose());

    test('refreshes only the most recent pane in the active branch', () async {
      var leftCalls = 0;
      var rightCalls = 0;
      var settingsCalls = 0;

      Future<void> left() async => leftCalls++;
      Future<void> right() async => rightCalls++;
      Future<void> settings() async => settingsCalls++;

      registry.register('courses', left);
      registry.register('courses', right);
      registry.register('settings', settings);

      await registry.refreshActive('courses');
      expect(leftCalls, 0);
      expect(rightCalls, 1);
      expect(settingsCalls, 0);

      await registry.refreshActive('settings');
      expect(settingsCalls, 1);
    });

    test(
      'unregistering the active pane falls back to the previous one',
      () async {
        var leftCalls = 0;
        var rightCalls = 0;

        Future<void> left() async => leftCalls++;
        Future<void> right() async => rightCalls++;

        registry.register('courses', left);
        registry.register('courses', right);
        registry.unregister('courses', right);

        await registry.refreshActive('courses');
        expect(leftCalls, 1);
        expect(rightCalls, 0);
      },
    );

    test('unknown or empty scopes do nothing', () async {
      await registry.refreshActive('courses');
      expect(container.read(refreshRegistryProvider), isEmpty);
    });
  });
}
