import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  group('ModuleItem completion_requirement parsing', () {
    test('parses must_view, must_submit, must_contribute, and must_mark_done', () {
      final mustView = ModuleItem.fromJson(const {
        'id': 1,
        'title': 'Syllabus',
        'type': 'Page',
        'completion_requirement': {
          'type': 'must_view',
          'completed': true,
        },
      });
      expect(mustView.completed, isTrue);
      expect(mustView.requirementType, 'must_view');
      expect(mustView.requirementMinScore, isNull);

      final mustSubmit = ModuleItem.fromJson(const {
        'id': 2,
        'title': 'Lab 1',
        'type': 'Assignment',
        'completion_requirement': {
          'type': 'must_submit',
          'completed': false,
        },
      });
      expect(mustSubmit.completed, isFalse);
      expect(mustSubmit.requirementType, 'must_submit');
      expect(mustSubmit.requirementMinScore, isNull);

      final mustContribute = ModuleItem.fromJson(const {
        'id': 3,
        'title': 'Week 1 Discussion',
        'type': 'Discussion',
        'completion_requirement': {
          'type': 'must_contribute',
          'completed': false,
        },
      });
      expect(mustContribute.completed, isFalse);
      expect(mustContribute.requirementType, 'must_contribute');
      expect(mustContribute.requirementMinScore, isNull);

      final mustMarkDone = ModuleItem.fromJson(const {
        'id': 4,
        'title': 'Reading checklist',
        'type': 'Page',
        'completion_requirement': {
          'type': 'must_mark_done',
          'completed': true,
        },
      });
      expect(mustMarkDone.completed, isTrue);
      expect(mustMarkDone.requirementType, 'must_mark_done');
      expect(mustMarkDone.requirementMinScore, isNull);
    });

    test('parses min_score with integer and decimal min_score values', () {
      final intScore = ModuleItem.fromJson(const {
        'id': 5,
        'title': 'Quiz 1',
        'type': 'Quiz',
        'completion_requirement': {
          'type': 'min_score',
          'min_score': 8,
          'completed': false,
        },
      });
      expect(intScore.completed, isFalse);
      expect(intScore.requirementType, 'min_score');
      expect(intScore.requirementMinScore, 8.0);

      final decimalScore = ModuleItem.fromJson(const {
        'id': 6,
        'title': 'Quiz 2',
        'type': 'Quiz',
        'completion_requirement': {
          'type': 'min_score',
          'min_score': 7.5,
          'completed': true,
        },
      });
      expect(decimalScore.completed, isTrue);
      expect(decimalScore.requirementType, 'min_score');
      expect(decimalScore.requirementMinScore, 7.5);
    });

    test('leaves requirement fields null when completion_requirement is absent', () {
      final item = ModuleItem.fromJson(const {
        'id': 7,
        'title': 'Optional reading',
        'type': 'Page',
      });
      expect(item.completed, isNull);
      expect(item.requirementType, isNull);
      expect(item.requirementMinScore, isNull);
    });
  });
}
