import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas_studio/srt_to_vtt.dart';

void main() {
  group('srtToVtt', () {
    test('prepends WEBVTT header and converts timestamp commas to dots', () {
      const srt = '1\n00:00:01,000 --> 00:00:02,500\nHi\n';
      expect(
        srtToVtt(srt),
        'WEBVTT\n\n1\n00:00:01.000 --> 00:00:02.500\nHi\n',
      );
    });

    test('leaves commas in caption text untouched', () {
      const srt = '1\n00:00:01,000 --> 00:00:02,500\nHello, world, today\n';
      expect(
        srtToVtt(srt),
        'WEBVTT\n\n1\n00:00:01.000 --> 00:00:02.500\nHello, world, today\n',
      );
    });
  });
}
