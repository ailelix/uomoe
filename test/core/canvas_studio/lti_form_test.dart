import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas_studio/lti_form.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  final fixtureHtml = File(
    'test/fixtures/canvas_studio/lti_launch_form.html',
  ).readAsStringSync();

  group('parseLtiForm', () {
    test('extracts action and all hidden inputs with decoded HTML entities', () {
      final form = parseLtiForm(fixtureHtml);

      expect(
        form.action,
        Uri.parse('https://uom.instructuremedia.com/lti/launch'),
      );
      expect(form.fields, {
        'oauth_signature': 'FAKE',
        'oauth_nonce': 'n',
        'lti_message_type': 'basic-lti-launch-request',
        'custom_canvas_course_id': '86631',
        'context_title': 'COMP22111 & Digital Systems',
        'custom_empty': '',
      });
    });

    test('throws ServiceFailureException when launch form is missing', () {
      expect(
        () => parseLtiForm('<html><body><form action="/other"></form></body></html>'),
        throwsA(isA<ServiceFailureException>()),
      );
    });
  });
}
