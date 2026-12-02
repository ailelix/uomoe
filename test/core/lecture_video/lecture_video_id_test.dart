import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  const id = '00000000-097c-a479-0000-01a1103a0400';

  group('lectureVideoIdOf', () {
    test('recognises embedded and weblounge-files URLs', () {
      expect(
        lectureVideoIdOf(Uri.parse('https://video.manchester.ac.uk/embedded/$id')),
        id,
      );
      expect(
        lectureVideoIdOf(
          Uri.parse('https://video.manchester.ac.uk/embedded/$id/'),
        ),
        id,
      );
      expect(
        lectureVideoIdOf(
          Uri.parse('https://video.manchester.ac.uk/embedded/$id?x=1'),
        ),
        id,
      );
      expect(
        lectureVideoIdOf(Uri.parse('http://video.manchester.ac.uk/embedded/$id')),
        id,
      );
      expect(
        lectureVideoIdOf(
          Uri.parse('https://video.manchester.ac.uk/weblounge-files/$id'),
        ),
        id,
      );
      expect(
        lectureVideoIdOf(
          Uri.parse('https://VIDEO.MANCHESTER.AC.UK/embedded/$id'),
        ),
        id,
      );
    });

    test('rejects portal pages, other hosts, invalid IDs and incomplete paths', () {
      expect(
        lectureVideoIdOf(
          Uri.parse(
            'https://video.manchester.ac.uk/lectures/1e14164322202e41d38a13acbddc1be6/3b095faa-bdf9-4947-a2b6-944ef1d6c38a/',
          ),
        ),
        isNull,
      );
      expect(
        lectureVideoIdOf(Uri.parse('https://example.com/embedded/$id')),
        isNull,
      );
      expect(
        lectureVideoIdOf(
          Uri.parse('https://video.manchester.ac.uk/embedded/not-an-id'),
        ),
        isNull,
      );
      expect(
        lectureVideoIdOf(Uri.parse('https://video.manchester.ac.uk/embedded/')),
        isNull,
      );
    });
  });
}
