import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  group('canvasMediaFileIdOf', () {
    test('extracts the file id from a media_attachments_iframe embed', () {
      final url = Uri.parse(
        'https://canvas.manchester.ac.uk/media_attachments_iframe/16599337'
        '?embedded=true&type=video&verifier=3760a634',
      );
      expect(canvasMediaFileIdOf(url), 16599337);
    });

    test('ignores other hosts, paths and malformed ids', () {
      for (final raw in [
        'https://example.com/media_attachments_iframe/1',
        'https://canvas.manchester.ac.uk/media_objects_iframe/m-abc',
        'https://canvas.manchester.ac.uk/media_attachments_iframe/abc',
        'https://canvas.manchester.ac.uk/media_attachments_iframe/0',
        'https://canvas.manchester.ac.uk/media_attachments_iframe',
        'https://canvas.manchester.ac.uk/files/1/download',
        'ftp://canvas.manchester.ac.uk/media_attachments_iframe/1',
      ]) {
        expect(canvasMediaFileIdOf(Uri.parse(raw)), isNull, reason: raw);
      }
    });
  });
}
