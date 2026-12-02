import 'package:html/parser.dart' as html_parser;

import '../common/errors.dart';

/// Parsed LTI 1.1 auto-submit form from a Canvas `sessionless_launch` page.
class LtiForm {
  const LtiForm({required this.action, required this.fields});

  final Uri action;
  final Map<String, String> fields;
}

/// Extracts the Studio LTI launch `<form>` and all its hidden input fields.
LtiForm parseLtiForm(String html) {
  final doc = html_parser.parse(html);
  final form = doc.querySelector('form[action\$="/lti/launch"]');
  if (form == null) {
    throw const ServiceFailureException('Missing Studio LTI launch form');
  }

  final rawAction = form.attributes['action']?.trim();
  final action = rawAction == null ? null : Uri.tryParse(rawAction);
  if (action == null ||
      !action.hasScheme ||
      (action.scheme != 'http' && action.scheme != 'https')) {
    throw const ServiceFailureException('Invalid Studio LTI form action URL');
  }

  final fields = <String, String>{};
  for (final input in form.querySelectorAll('input')) {
    final type = input.attributes['type']?.trim().toLowerCase();
    if (type != 'hidden') continue;
    final name = input.attributes['name'];
    if (name == null || name.isEmpty) continue;
    fields[name] = input.attributes['value'] ?? '';
  }

  return LtiForm(action: action, fields: fields);
}
