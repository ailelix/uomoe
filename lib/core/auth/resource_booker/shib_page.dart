import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

sealed class ShibPage {
  const ShibPage();
}

final class ShibAutoPost extends ShibPage {
  const ShibAutoPost({required this.action, required this.fields});

  final Uri action;
  final Map<String, String> fields;
}

final class ShibLoginForm extends ShibPage {
  const ShibLoginForm({required this.action, required this.hiddenFields});

  final Uri action;
  final Map<String, String> hiddenFields;
}

final class ShibStaleRequest extends ShibPage {
  const ShibStaleRequest();
}

final class ShibUnknown extends ShibPage {
  const ShibUnknown();
}

/// Classifies an HTML response encountered along the Shibboleth SAML flow.
ShibPage classifyShibPage(Uri pageUrl, String html) {
  final doc = html_parser.parse(html);
  for (final form in doc.querySelectorAll('form')) {
    final inputs = form.querySelectorAll('input');
    final names = {
      for (final input in inputs)
        if ((input.attributes['name'] ?? '').isNotEmpty)
          input.attributes['name']!,
    };

    // Shibboleth client-storage pages, both the read step ("Loading Session
    // Information", has shib_idp_ls_supported) and the write step ("Saving
    // Session Information", shown when an IdP session already exists). A
    // browser auto-submits them via JS; we report success for every slot.
    if (names.any((n) => n.startsWith('shib_idp_ls_'))) {
      final fields = _collectInputs(inputs);
      for (final name in names) {
        if (name == 'shib_idp_ls_supported' ||
            name.startsWith('shib_idp_ls_success.')) {
          fields[name] = 'true';
        } else if (name.startsWith('shib_idp_ls_exception.')) {
          fields[name] = '';
        }
      }
      fields['_eventId_proceed'] = '';
      return ShibAutoPost(
        action: _resolveAction(pageUrl, form),
        fields: fields,
      );
    }

    if (names.contains('SAMLResponse') || names.contains('SAMLRequest')) {
      return ShibAutoPost(
        action: _resolveAction(pageUrl, form),
        fields: _collectInputs(inputs),
      );
    }

    if (names.contains('j_username') && names.contains('j_password')) {
      final hidden = <String, String>{};
      for (final input in inputs) {
        final name = input.attributes['name'];
        final type = (input.attributes['type'] ?? '').toLowerCase();
        if (name != null && name.isNotEmpty && type == 'hidden') {
          hidden[name] = input.attributes['value'] ?? '';
        }
      }
      return ShibLoginForm(
        action: _resolveAction(pageUrl, form),
        hiddenFields: hidden,
      );
    }
  }

  final bodyText = doc.body?.text ?? html;
  if (bodyText.contains('Stale Request')) {
    return const ShibStaleRequest();
  }

  return const ShibUnknown();
}

Uri _resolveAction(Uri pageUrl, Element form) {
  final action = form.attributes['action'];
  if (action == null || action.isEmpty) return pageUrl;
  return pageUrl.resolve(action);
}

Map<String, String> _collectInputs(List<Element> inputs) {
  final fields = <String, String>{};
  for (final input in inputs) {
    final name = input.attributes['name'];
    if (name == null || name.isEmpty) continue;
    fields[name] = input.attributes['value'] ?? '';
  }
  return fields;
}
