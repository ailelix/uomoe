import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';

ModuleItem _item({
  required int id,
  String title = 'Item',
  required String type,
  int? contentId,
  String? pageUrl,
  Uri? htmlUrl,
}) {
  return ModuleItem(
    id: id,
    title: title,
    type: type,
    contentId: contentId,
    pageUrl: pageUrl,
    htmlUrl: htmlUrl,
  );
}

CanvasModule _module(int id, List<ModuleItem> items) {
  return CanvasModule(
    id: id,
    name: 'Module $id',
    position: id,
    items: items,
  );
}

void main() {
  final modules = [
    _module(1, [
      _item(id: 1, title: 'Heading', type: 'SubHeader'),
      _item(id: 2, title: 'Page A', type: 'Page', pageUrl: 'a'),
      _item(
        id: 3,
        title: 'Broken link',
        type: 'ExternalUrl',
        htmlUrl: Uri.parse('/courses/5/modules/items/3'),
      ),
    ]),
    _module(2, [
      _item(id: 4, title: 'Assignment', type: 'Assignment', contentId: 10),
      _item(id: 5, title: 'Discussion', type: 'Discussion', contentId: 20),
      _item(id: 6, title: 'File', type: 'File', contentId: 30),
      _item(id: 7, title: 'Quiz', type: 'Quiz', htmlUrl: Uri.parse('/x')),
    ]),
  ];

  group('moduleSequenceItems', () {
    test('flattens modules in order and skips subheaders/untappable items', () {
      final items = moduleSequenceItems(modules, courseId: 5);

      expect(items.map((item) => item.id), [2, 4, 5, 6, 7]);
    });
  });

  group('moduleSequenceFor', () {
    test('finds neighbours by explicit module item id across modules', () {
      final position = moduleSequenceFor(
        modules,
        courseId: 5,
        moduleItemId: 2,
      );

      expect(position, isNotNull);
      expect(position!.previous, isNull);
      expect(position.next?.id, 4);
    });

    test('returns null when the explicit id is missing', () {
      expect(
        moduleSequenceFor(modules, courseId: 5, moduleItemId: 999),
        isNull,
      );
    });

    test('finds a page by slug fallback', () {
      final position = moduleSequenceFor(
        modules,
        courseId: 5,
        asset: const ModuleAsset(type: 'page', pageUrl: 'a'),
      );

      expect(position?.next?.id, 4);
    });

    test('finds assignment, discussion, and file items by content id', () {
      for (final (type, contentId, previousId, nextId) in [
        ('assignment', 10, 2, 5),
        ('discussion', 20, 4, 6),
        ('file', 30, 5, 7),
      ]) {
        final position = moduleSequenceFor(
          modules,
          courseId: 5,
          asset: ModuleAsset(type: type, contentId: contentId),
        );

        expect(position, isNotNull, reason: type);
        expect(position!.previous?.id, previousId, reason: type);
        expect(position.next?.id, nextId, reason: type);
      }
    });

    test('returns null when the asset fallback matches more than one item', () {
      final ambiguous = [
        _module(1, [
          _item(id: 1, type: 'Page', pageUrl: 'same'),
          _item(id: 2, type: 'Page', pageUrl: 'same'),
        ]),
      ];

      expect(
        moduleSequenceFor(
          ambiguous,
          courseId: 5,
          asset: const ModuleAsset(type: 'page', pageUrl: 'same'),
        ),
        isNull,
      );
    });

    test('returns null when no item matches', () {
      expect(
        moduleSequenceFor(
          modules,
          courseId: 5,
          asset: const ModuleAsset(type: 'page', pageUrl: 'missing'),
        ),
        isNull,
      );
    });

    test('returns an empty position at the sequence end', () {
      final position = moduleSequenceFor(
        modules,
        courseId: 5,
        moduleItemId: 7,
      );

      expect(position, isNotNull);
      expect(position!.next, isNull);
      expect(position.previous?.id, 6);
    });
  });

  group('moduleItemLocation', () {
    test('adds module_item_id when the course is already in the path', () {
      expect(
        moduleItemLocation(
          '/courses/5/pages/week-1',
          courseId: 5,
          moduleItemId: 42,
        ),
        '/courses/5/pages/week-1?module_item_id=42',
      );
    });

    test('adds course_id for file and video routes and preserves queries', () {
      expect(
        moduleItemLocation('/files/77', courseId: 5, moduleItemId: 42),
        '/files/77?module_item_id=42&course_id=5',
      );
      expect(
        moduleItemLocation(
          '/courses/studio/5/media-1?t=95',
          courseId: 5,
          moduleItemId: 42,
        ),
        '/courses/studio/5/media-1?t=95&module_item_id=42&course_id=5',
      );
    });
  });
}
