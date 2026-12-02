import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';

CanvasModule _module({
  required int id,
  String name = 'Module',
  int position = 1,
  String? state,
  DateTime? unlockAt,
  List<ModuleItem> items = const [],
  List<int> prerequisiteModuleIds = const [],
  bool requireSequentialProgress = false,
}) {
  return CanvasModule(
    id: id,
    name: name,
    position: position,
    state: state,
    unlockAt: unlockAt,
    itemsCount: items.length,
    items: items,
    prerequisiteModuleIds: prerequisiteModuleIds,
    requireSequentialProgress: requireSequentialProgress,
  );
}

ModuleItem _item({
  required int id,
  String title = 'Item',
  required String type,
  int? contentId,
  String? pageUrl,
  Uri? externalUrl,
  Uri? htmlUrl,
  bool? completed,
  String? requirementType,
  double? requirementMinScore,
}) {
  return ModuleItem(
    id: id,
    title: title,
    type: type,
    contentId: contentId,
    pageUrl: pageUrl,
    externalUrl: externalUrl,
    htmlUrl: htmlUrl,
    completed: completed,
    requirementType: requirementType,
    requirementMinScore: requirementMinScore,
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 1, 12, 0);

  group('defaultExpandedModuleId', () {
    test('returns the first incomplete unlocked module', () {
      final modules = [
        _module(id: 1, name: 'Week 1', state: 'completed'),
        _module(id: 2, name: 'Week 2', state: 'started'),
        _module(id: 3, name: 'Week 3', state: 'unlocked'),
      ];

      expect(defaultExpandedModuleId(modules, now: now), 2);
    });

    test('treats a module with all tracked items completed as complete', () {
      final modules = [
        _module(
          id: 1,
          items: [
            _item(id: 10, type: 'Page', completed: true),
            _item(id: 11, type: 'SubHeader'),
          ],
        ),
        _module(
          id: 2,
          items: [
            _item(id: 12, type: 'Page', completed: false),
          ],
        ),
      ];

      expect(defaultExpandedModuleId(modules, now: now), 2);
    });

    test('skips locked modules and returns null when none are unlocked and incomplete', () {
      final modules = [
        _module(id: 1, state: 'completed'),
        _module(id: 2, state: 'locked'),
        _module(
          id: 3,
          state: 'unlocked',
          unlockAt: DateTime.utc(2026, 12, 5),
        ),
      ];

      expect(defaultExpandedModuleId(modules, now: now), isNull);
    });

    test('returns null when all modules are completed', () {
      final modules = [
        _module(id: 1, state: 'completed'),
        _module(id: 2, state: 'completed'),
      ];

      expect(defaultExpandedModuleId(modules, now: now), isNull);
    });
  });

  group('isModuleLocked and prerequisiteModuleNames', () {
    test('detects locked by state or future unlockAt', () {
      expect(
        isModuleLocked(_module(id: 1, state: 'locked'), now: now),
        isTrue,
      );
      expect(
        isModuleLocked(
          _module(id: 2, state: 'unlocked', unlockAt: DateTime.utc(2026, 12, 2)),
          now: now,
        ),
        isTrue,
      );
      expect(
        isModuleLocked(
          _module(id: 3, state: 'unlocked', unlockAt: DateTime.utc(2026, 11, 30)),
          now: now,
        ),
        isFalse,
      );
    });

    test('resolves prerequisite module names in order and skips unknown ids', () {
      final all = [
        _module(id: 1, name: 'Introduction'),
        _module(id: 2, name: 'Week 1'),
        _module(id: 3, name: 'Week 2', prerequisiteModuleIds: [2, 99, 1]),
      ];

      expect(
        prerequisiteModuleNames(all[2], all),
        ['Week 1', 'Introduction'],
      );
    });
  });

  group('itemStatesForModule and requirementKeyForItem', () {
    test('marks non-subheader items locked when module is locked', () {
      final module = _module(
        id: 1,
        state: 'locked',
        items: [
          _item(id: 1, type: 'SubHeader'),
          _item(id: 2, type: 'Page', completed: false),
          _item(id: 3, type: 'Assignment'),
        ],
      );

      final states = itemStatesForModule(module, now: now);
      expect(states, [
        ModuleItemState.none,
        ModuleItemState.locked,
        ModuleItemState.locked,
      ]);

      expect(
        requirementKeyForItem(
          module.items[0],
          state: states[0],
          moduleLocked: true,
        ),
        ModuleRequirementKey.none,
      );
      expect(
        requirementKeyForItem(
          module.items[1],
          state: states[1],
          moduleLocked: true,
        ),
        ModuleRequirementKey.lockedByPrerequisite,
      );
    });

    test('locks items after an incomplete item when requireSequentialProgress is true', () {
      final module = _module(
        id: 1,
        requireSequentialProgress: true,
        items: [
          _item(id: 1, type: 'Page', completed: true),
          _item(id: 2, type: 'Assignment', completed: false),
          _item(id: 3, type: 'SubHeader'),
          _item(id: 4, type: 'Quiz', completed: false),
          _item(id: 5, type: 'File'),
        ],
      );

      final states = itemStatesForModule(module, now: now);
      expect(states, [
        ModuleItemState.completed,
        ModuleItemState.incomplete,
        ModuleItemState.none,
        ModuleItemState.locked,
        ModuleItemState.locked,
      ]);

      expect(
        requirementKeyForItem(
          module.items[0],
          state: states[0],
          moduleLocked: false,
        ),
        ModuleRequirementKey.completed,
      );
      expect(
        requirementKeyForItem(
          module.items[1],
          state: states[1],
          moduleLocked: false,
        ),
        ModuleRequirementKey.required,
      );
      expect(
        requirementKeyForItem(
          module.items[3],
          state: states[3],
          moduleLocked: false,
        ),
        ModuleRequirementKey.lockedBySequence,
      );
    });

    test('maps completion requirement types for incomplete items and preserves completed/locked states', () {
      expect(
        requirementKeyForItem(
          _item(
            id: 1,
            type: 'Page',
            completed: false,
            requirementType: 'must_view',
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.mustView,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 2,
            type: 'Assignment',
            completed: false,
            requirementType: 'must_submit',
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.mustSubmit,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 3,
            type: 'Discussion',
            completed: false,
            requirementType: 'must_contribute',
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.mustContribute,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 4,
            type: 'Quiz',
            completed: false,
            requirementType: 'min_score',
            requirementMinScore: 8.5,
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.minScore,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 5,
            type: 'Quiz',
            completed: false,
            requirementType: 'min_score',
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.required,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 6,
            type: 'Page',
            completed: false,
            requirementType: 'must_mark_done',
          ),
          state: ModuleItemState.incomplete,
          moduleLocked: false,
        ),
        ModuleRequirementKey.mustMarkDone,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 7,
            type: 'Page',
            completed: true,
            requirementType: 'must_view',
          ),
          state: ModuleItemState.completed,
          moduleLocked: false,
        ),
        ModuleRequirementKey.completed,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 8,
            type: 'Assignment',
            completed: false,
            requirementType: 'must_submit',
          ),
          state: ModuleItemState.locked,
          moduleLocked: true,
        ),
        ModuleRequirementKey.lockedByPrerequisite,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 9,
            type: 'Assignment',
            completed: false,
            requirementType: 'must_submit',
          ),
          state: ModuleItemState.locked,
          moduleLocked: false,
        ),
        ModuleRequirementKey.lockedBySequence,
      );
      expect(
        requirementKeyForItem(
          _item(
            id: 10,
            type: 'Page',
            requirementType: 'must_view',
          ),
          state: ModuleItemState.none,
          moduleLocked: false,
        ),
        ModuleRequirementKey.mustView,
      );
    });
  });

  group('targetForModuleItem', () {
    test('routes native item types to their §5.5 routes', () {
      expect(
        targetForModuleItem(
          _item(id: 1, type: 'Page', pageUrl: 'week-1'),
          courseId: 5,
        ),
        const ModuleNativeRoute('/courses/5/pages/week-1'),
      );
      expect(
        targetForModuleItem(
          _item(id: 2, type: 'File', contentId: 77),
          courseId: 5,
        ),
        const ModuleNativeRoute('/files/77'),
      );
      expect(
        targetForModuleItem(
          _item(id: 3, type: 'Assignment', contentId: 88),
          courseId: 5,
        ),
        const ModuleNativeRoute('/courses/5/assignments/88'),
      );
      expect(
        targetForModuleItem(
          _item(id: 4, type: 'Discussion', contentId: 99),
          courseId: 5,
        ),
        const ModuleNativeRoute('/courses/5/discussions/99'),
      );
    });

    test('routes Quiz and ExternalTool to CanvasWeb, ExternalUrl to ExternalBrowser, SubHeader to NotTappable', () {
      expect(
        targetForModuleItem(
          _item(
            id: 5,
            type: 'Quiz',
            htmlUrl: Uri.parse('https://canvas.manchester.ac.uk/courses/5/quizzes/12'),
          ),
          courseId: 5,
        ),
        ModuleCanvasWeb(
          Uri.parse('https://canvas.manchester.ac.uk/courses/5/quizzes/12'),
        ),
      );
      expect(
        targetForModuleItem(
          _item(
            id: 6,
            type: 'ExternalTool',
            htmlUrl: Uri.parse('/courses/5/modules/items/6'),
          ),
          courseId: 5,
        ),
        ModuleCanvasWeb(
          Uri.parse('https://canvas.manchester.ac.uk/courses/5/modules/items/6'),
        ),
      );
      expect(
        targetForModuleItem(
          _item(
            id: 7,
            type: 'ExternalUrl',
            externalUrl: Uri.parse('https://example.org/reading'),
          ),
          courseId: 5,
        ),
        ModuleExternalBrowser(Uri.parse('https://example.org/reading')),
      );
      expect(
        targetForModuleItem(
          _item(id: 8, type: 'SubHeader'),
          courseId: 5,
        ),
        const ModuleNotTappable(),
      );
    });

    test('routes ExternalUrl lecture recordings to /video/:videoId and keeps portal pages external', () {
      const videoId = '00000000-097c-a479-0000-01a1103a0400';
      expect(
        targetForModuleItem(
          _item(
            id: 9,
            type: 'ExternalUrl',
            externalUrl: Uri.parse(
              'https://video.manchester.ac.uk/embedded/$videoId',
            ),
          ),
          courseId: 5,
        ),
        const ModuleNativeRoute('/courses/video/$videoId'),
      );

      final portalUrl = Uri.parse(
        'https://video.manchester.ac.uk/lectures/97b0f6243b3e24afc5709b5edb302d30/',
      );
      expect(
        targetForModuleItem(
          _item(
            id: 10,
            type: 'ExternalUrl',
            externalUrl: portalUrl,
          ),
          courseId: 5,
        ),
        ModuleExternalBrowser(portalUrl),
      );
    });

    test('routes ExternalTool Studio embeds to /studio/:courseId/:mediaId and keeps non-Studio ExternalTool in CanvasWeb',
        () {
      const mediaId = '5e05fb7d-a94a-4b78-a6d6-c874adef298b-14107';
      expect(
        targetForModuleItem(
          _item(
            id: 11,
            type: 'ExternalTool',
            externalUrl: Uri.parse(
              'https://uom.instructuremedia.com/lti/launch?custom_arc_launch_type=bare_embed&custom_arc_media_id=$mediaId&custom_arc_start_at=0',
            ),
            htmlUrl: Uri.parse(
              'https://canvas.manchester.ac.uk/courses/86639/modules/items/11',
            ),
          ),
          courseId: 86639,
        ),
        const ModuleNativeRoute('/courses/studio/86639/$mediaId'),
      );

      final nonStudioHtml = Uri.parse(
        'https://canvas.manchester.ac.uk/courses/86639/modules/items/12',
      );
      expect(
        targetForModuleItem(
          _item(
            id: 12,
            type: 'ExternalTool',
            externalUrl: Uri.parse('https://example.com/lti/tool'),
            htmlUrl: nonStudioHtml,
          ),
          courseId: 86639,
        ),
        ModuleCanvasWeb(nonStudioHtml),
      );
    });
  });

  group('sortPagesWithFrontPageFirst and announcement helpers', () {
    test('pins front page before other pages preserving relative order', () {
      final pages = [
        const CanvasPageSummary(url: 'alpha', title: 'Alpha'),
        const CanvasPageSummary(url: 'welcome', title: 'Welcome', frontPage: true),
        const CanvasPageSummary(url: 'beta', title: 'Beta'),
      ];

      expect(
        sortPagesWithFrontPageFirst(pages).map((p) => p.url),
        ['welcome', 'alpha', 'beta'],
      );
    });

    test('sorts announcements newest first with nulls last and detects unread', () {
      final a1 = Announcement(
        id: 1,
        title: 'Old',
        postedAt: DateTime.utc(2026, 11, 1),
        readState: 'read',
      );
      final a2 = Announcement(
        id: 2,
        title: 'Newest',
        postedAt: DateTime.utc(2026, 12, 1),
        readState: 'unread',
      );
      final a3 = const Announcement(
        id: 3,
        title: 'Undated',
      );

      final sorted = sortAnnouncementsNewestFirst([a3, a1, a2]);
      expect(sorted.map((a) => a.id), [2, 1, 3]);
      expect(isAnnouncementUnread(a1), isFalse);
      expect(isAnnouncementUnread(a2), isTrue);
      expect(isAnnouncementUnread(a3), isTrue);
    });
  });
}
