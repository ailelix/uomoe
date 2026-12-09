import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/update/apk_installer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('uk.felixchen.uomoe/updater');
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'supportedAbis':
              return <String>['arm64-v8a', 'armeabi-v7a'];
            case 'canInstall':
              return true;
            case 'openInstallSettings':
            case 'install':
              return null;
            default:
              throw MissingPluginException(call.method);
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('MethodChannelApkInstaller forwards method calls and arguments', () async {
    final installer = MethodChannelApkInstaller();

    expect(await installer.supportedAbis(), ['arm64-v8a', 'armeabi-v7a']);
    expect(await installer.canInstall(), isTrue);
    await installer.openInstallSettings();
    await installer.install('/x.apk');

    expect(calls.map((c) => c.method).toList(), [
      'supportedAbis',
      'canInstall',
      'openInstallSettings',
      'install',
    ]);
    expect(calls[3].arguments, {'path': '/x.apk'});
  });
}
