import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/shared/local_file_actions.dart';

void main() {
  group('shareOpensWithDefaultApp', () {
    test('desktop opens with the default app', () {
      for (final platform in [
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(
          shareOpensWithDefaultApp(platform: platform, isWeb: false),
          isTrue,
        );
      }
    });

    test('mobile and web use the share sheet', () {
      expect(
        shareOpensWithDefaultApp(
          platform: TargetPlatform.android,
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        shareOpensWithDefaultApp(platform: TargetPlatform.iOS, isWeb: false),
        isFalse,
      );
      expect(
        shareOpensWithDefaultApp(platform: TargetPlatform.linux, isWeb: true),
        isFalse,
      );
    });
  });

  group('shareFileName', () {
    test('uses the title with the stored extension', () {
      expect(
        shareFileName('COMP22111 - 06-Oct', '/data/videos/abc/video.mp4'),
        'COMP22111 - 06-Oct.mp4',
      );
    });

    test('does not duplicate an extension already in the title', () {
      expect(
        shareFileName('Lecture 1.pdf', '/data/files/42/Lecture_1.pdf'),
        'Lecture 1.pdf',
      );
      expect(shareFileName('Notes.PDF', '/x/notes.pdf'), 'Notes.PDF');
    });

    test('replaces characters invalid in file names', () {
      expect(
        shareFileName('Week 2: Intro/Overview?', r'C:\dl\video.mp4'),
        'Week 2_ Intro_Overview_.mp4',
      );
    });

    test('falls back to the stored name for a blank title', () {
      expect(shareFileName('  ', '/data/videos/abc/video.mp4'), 'video.mp4');
    });

    test('handles stored files without an extension', () {
      expect(shareFileName('Readme', '/data/files/7/README'), 'Readme');
    });
  });

  group('gvariantStringArray', () {
    test('wraps a file URI in a GVariant string array', () {
      expect(
        gvariantStringArray(Uri.file('/home/u/Lecture 1.pdf')),
        "['file:///home/u/Lecture%201.pdf']",
      );
    });

    test('escapes quotes and backslashes', () {
      expect(
        gvariantStringArray(Uri.parse("file:///a/it's.pdf")),
        r"['file:///a/it\'s.pdf']",
      );
    });
  });

  test('show in folder is desktop-only', () {
    expect(
      canRevealInFileManager(platform: TargetPlatform.linux, isWeb: false),
      isTrue,
    );
    expect(
      canRevealInFileManager(platform: TargetPlatform.android, isWeb: false),
      isFalse,
    );
  });
}
