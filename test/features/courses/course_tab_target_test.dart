import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_tab_target.dart';

CourseTab _tab(
  String id, {
  String label = 'Tab',
  String type = 'internal',
  bool hidden = false,
  int position = 1,
  String? htmlUrl,
}) {
  return CourseTab(
    id: id,
    label: label,
    type: type,
    hidden: hidden,
    position: position,
    htmlUrl: htmlUrl,
  );
}

void main() {
  group('targetForTab — native tabs', () {
    test('maps every native tab id to its §5.5 route', () {
      const courseId = 88155;
      final expected = <String, String>{
        'modules': '/courses/88155/modules',
        'assignments': '/courses/88155/assignments',
        'discussions': '/courses/88155/discussions',
        'announcements': '/courses/88155/announcements',
        'files': '/courses/88155/files',
        'pages': '/courses/88155/pages',
        'grades': '/courses/88155/grades',
        'syllabus': '/courses/88155/syllabus',
      };

      for (final entry in expected.entries) {
        expect(
          targetForTab(
            _tab(entry.key),
            courseId: courseId,
            defaultView: null,
          ),
          NativeTab(entry.value),
          reason: 'tab id "${entry.key}"',
        );
      }
    });

    test('resolves home tab by defaultView', () {
      const courseId = 5;
      final home = _tab('home', label: 'Home');

      expect(
        targetForTab(home, courseId: courseId, defaultView: 'wiki'),
        const NativeTab('/courses/5/pages/front_page'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: 'modules'),
        const NativeTab('/courses/5/modules'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: 'syllabus'),
        const NativeTab('/courses/5/syllabus'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: 'assignments'),
        const NativeTab('/courses/5/assignments'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: 'feed'),
        const NativeTab('/courses/5/modules'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: 'unknown_view'),
        const NativeTab('/courses/5/modules'),
      );
      expect(
        targetForTab(home, courseId: courseId, defaultView: null),
        const NativeTab('/courses/5/modules'),
      );
    });
  });

  group('targetForTab — external tools', () {
    test('maps context_external_tool_42 to ExternalToolTab', () {
      final tab = _tab(
        'context_external_tool_42',
        label: 'Reading List',
        type: 'external',
        htmlUrl: '/courses/5/external_tools/42',
      );
      expect(
        targetForTab(tab, courseId: 5, defaultView: 'modules'),
        const ExternalToolTab('context_external_tool_42'),
      );
    });
  });

  group('targetForTab — unknown / web fallback (Review Focus 5)', () {
    test('maps people and unknown ids with absolute or relative htmlUrl to WebTab', () {
      expect(
        targetForTab(
          _tab(
            'people',
            label: 'People',
            htmlUrl: '/courses/5/users',
          ),
          courseId: 5,
          defaultView: 'modules',
        ),
        WebTab(Uri.parse('https://canvas.manchester.ac.uk/courses/5/users')),
      );

      expect(
        targetForTab(
          _tab(
            'foo',
            label: 'Foo',
            type: 'unknown_type',
            htmlUrl: 'https://canvas.manchester.ac.uk/courses/5/foo',
          ),
          courseId: 5,
          defaultView: 'modules',
        ),
        WebTab(Uri.parse('https://canvas.manchester.ac.uk/courses/5/foo')),
      );
    });

    test('falls back to course root URL when htmlUrl is null or blank', () {
      expect(
        targetForTab(
          _tab('people', htmlUrl: null),
          courseId: 12,
          defaultView: null,
        ),
        WebTab(Uri.parse('https://canvas.manchester.ac.uk/courses/12')),
      );

      expect(
        targetForTab(
          _tab('foo', htmlUrl: '   '),
          courseId: 12,
          defaultView: null,
        ),
        WebTab(Uri.parse('https://canvas.manchester.ac.uk/courses/12')),
      );
    });
  });

  group('visibleTabs', () {
    test('drops hidden tabs and sorts remaining tabs ascending by position', () {
      final tabs = [
        _tab('grades', position: 4),
        _tab('files', position: 2, hidden: true),
        _tab('home', position: 1),
        _tab('modules', position: 3),
        _tab('people', position: 5),
        _tab('context_external_tool_9', position: 2, type: 'external'),
      ];

      final result = visibleTabs(tabs);
      expect(
        result.map((t) => t.id),
        ['home', 'context_external_tool_9', 'modules', 'grades', 'people'],
      );
    });

    test('preserves original order when positions are equal', () {
      final tabs = [
        _tab('a', position: 2),
        _tab('b', position: 2),
        _tab('c', position: 1),
      ];

      expect(visibleTabs(tabs).map((t) => t.id), ['c', 'a', 'b']);
    });
  });

  group('activeTabForLocation', () {
    final tabs = [
      _tab('home', position: 1),
      _tab('modules', position: 2),
      _tab('pages', position: 3),
      _tab('announcements', position: 4),
      _tab('assignments', position: 5),
    ];

    test('matches home for front_page when defaultView is wiki', () {
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/pages/front_page',
          courseId: 5,
          defaultView: 'wiki',
        )?.id,
        'home',
      );
    });

    test('matches pages for regular page detail and pages list', () {
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/pages',
          courseId: 5,
          defaultView: 'wiki',
        )?.id,
        'pages',
      );
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/pages/week-1-notes',
          courseId: 5,
          defaultView: 'wiki',
        )?.id,
        'pages',
      );
    });

    test('matches nested child routes to their parent section tab', () {
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/announcements/99',
          courseId: 5,
          defaultView: 'modules',
        )?.id,
        'announcements',
      );
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/assignments/42/submit',
          courseId: 5,
          defaultView: 'modules',
        )?.id,
        'assignments',
      );
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5/modules',
          courseId: 5,
          defaultView: 'modules',
        )?.id,
        'modules',
      );
    });

    test('returns null for the bare course root route', () {
      expect(
        activeTabForLocation(
          tabs,
          '/courses/5',
          courseId: 5,
          defaultView: 'wiki',
        ),
        isNull,
      );
    });
  });
}
