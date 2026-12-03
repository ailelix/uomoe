import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';

BookingForm _form() => BookingForm.fromJson(
      (jsonDecode(
                File('test/fixtures/resource_booker/mecd_booking_form.json')
                    .readAsStringSync(),
              ) as Map)
          .cast<String, Object?>(),
    );

void main() {
  test('maps FieldType numbers', () {
    final fields = _form().sections.single.fields;
    expect(
      fields.map((f) => f.kind),
      [
        BookingFormFieldKind.label,
        BookingFormFieldKind.numeric,
        BookingFormFieldKind.label,
        BookingFormFieldKind.singleChoice,
      ],
    );
  });

  test('single choice items', () {
    final reason = _form().sections.single.fields.last;
    expect(reason.items.length, 4);
    expect(reason.items.first.value, 'Staff Meeting');
  });

  test('numeric limits', () {
    final attendees = _form().sections.single.fields[1];
    expect(attendees.minimum, 1);
    expect(attendees.maximum, 25);
    expect(attendees.isMandatory, isTrue);
  });

  test('buildFormValue matches web client format', () {
    final form = _form();
    final value = form.buildFormValue({
      'f2': 6,
      'f4': 'Student Study/Meeting',
    });

    expect(value['Identity'], '4b0e7b2d-0d43-4e1f-9b2b-57e5a5c7e010');
    expect(value['Name'], 'MECD Meeting Rooms');
    final sections = value['Sections']! as List;
    final fields = (sections.first as Map)['Fields'] as List;

    final attendees = fields.firstWhere(
      (f) => (f as Map)['Identity'] == 'f2',
    ) as Map;
    expect(attendees['Values'], [6]);
    expect(attendees['FieldType'], 3);

    final reason = fields.firstWhere(
      (f) => (f as Map)['Identity'] == 'f4',
    ) as Map;
    expect(reason['Values'], ['Student Study/Meeting']);
    expect(reason['FieldType'], 4);

    final label = fields.firstWhere(
      (f) => (f as Map)['Identity'] == 'f1',
    ) as Map;
    expect(label['Values'], [
      'Please enter the number of attendees and the reason for your booking below.',
    ]);
  });

  test('inactive fields are skipped', () {
    final form = BookingForm.fromJson({
      'Identity': 'form',
      'Name': 'Form',
      'Sections': [
        {
          'Identity': 's',
          'Name': 'Main',
          'Rank': 0,
          'Fields': [
            {
              'Identity': 'on',
              'Rank': 0,
              'FieldType': 5,
              'Description': 'Note',
              'ShortDescription': 'Note',
              'IsActive': true,
            },
            {
              'Identity': 'off',
              'Rank': 1,
              'FieldType': 5,
              'Description': 'Old',
              'ShortDescription': 'Old',
              'IsActive': false,
            },
          ],
        },
      ],
    });

    final sections = form.buildFormValue({'on': 'hi', 'off': 'nope'})['Sections']!
        as List;
    final fields = (sections.single as Map)['Fields'] as List;
    expect(fields.length, 1);
    expect((fields.single as Map)['Identity'], 'on');
  });

  test('needsWebFallback for attachment field', () {
    final form = BookingForm.fromJson({
      'Identity': 'form',
      'Name': 'Form',
      'Sections': [
        {
          'Identity': 's',
          'Name': 'Main',
          'Rank': 0,
          'Fields': [
            {
              'Identity': 'f',
              'Rank': 0,
              'FieldType': 0,
              'Description': 'Upload',
              'ShortDescription': 'Upload',
              'IsActive': true,
            },
          ],
        },
      ],
    });

    expect(form.needsWebFallback, isTrue);
    expect(_form().needsWebFallback, isFalse);
  });

  test('field with unknown FieldType needs web fallback', () {
    final form = BookingForm.fromJson({
      'Identity': 'form',
      'Name': 'Form',
      'Sections': [
        {
          'Identity': 's',
          'Name': 'Main',
          'Rank': 0,
          'Fields': [
            {
              'Identity': 'f',
              'Rank': 0,
              'FieldType': 9,
              'Description': 'Future',
              'ShortDescription': 'Future',
              'IsActive': true,
            },
          ],
        },
      ],
    });

    expect(form.needsWebFallback, isTrue);
  });
}
