import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/features/video/video_prefs.dart';

void main() {
  test('returns default preferences when empty', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = VideoPrefs(await SharedPreferences.getInstance());

    expect(prefs.speed, 1.0);
    expect(prefs.captions, isFalse);
    expect(prefs.volume, 1.0);
    expect(prefs.progress('v1'), isNull);
  });

  test('saves and reads speed, captions, volume and progress', () async {
    SharedPreferences.setMockInitialValues({});
    final raw = await SharedPreferences.getInstance();
    final prefs = VideoPrefs(raw);

    await prefs.setSpeed(1.5);
    await prefs.setCaptions(true);
    await prefs.setVolume(0.4);
    await prefs.saveProgress(
      'v1',
      const Duration(seconds: 120),
      const Duration(seconds: 900),
    );
    await prefs.saveProgress(
      'v2',
      const Duration(seconds: 45),
      const Duration(seconds: 600),
    );

    expect(prefs.speed, 1.5);
    expect(prefs.captions, isTrue);
    expect(prefs.volume, 0.4);
    expect(prefs.progress('v1')?.position, const Duration(seconds: 120));
    expect(prefs.progress('v1')?.duration, const Duration(seconds: 900));
    expect(prefs.progress('v2')?.position, const Duration(seconds: 45));

    await prefs.clearProgress('v1');
    expect(prefs.progress('v1'), isNull);
    expect(prefs.progress('v2')?.position, const Duration(seconds: 45));
  });

  test('returns null without throwing on corrupt video.positions JSON', () async {
    SharedPreferences.setMockInitialValues({
      'video.positions': '{not-valid-json',
    });
    final prefs = VideoPrefs(await SharedPreferences.getInstance());

    expect(prefs.progress('v1'), isNull);
  });
}
