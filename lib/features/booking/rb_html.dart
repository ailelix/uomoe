import 'dart:async';

import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/html/style_filter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Renders school-provided Resource Booker HTML while keeping app theme
/// colours and opening links in the system browser.
class RbHtml extends StatelessWidget {
  const RbHtml({super.key, required this.html});

  final String html;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(color: colorScheme.onSurface);

    return SelectionArea(
      child: HtmlWidget(
        html,
        textStyle: textStyle,
        customStylesBuilder: (element) =>
            _stylesFor(element, colorScheme.primary),
        onTapUrl: (url) => _openExternal(context, url),
      ),
    );
  }

  Map<String, String>? _stylesFor(dom.Element element, Color primary) {
    final rawStyle = element.attributes.remove('style');
    final filtered = rawStyle == null
        ? <String, String>{}
        : filteredInlineStyles(
            parseInlineStyleAttribute(rawStyle),
            tag: element.localName,
          );
    if (element.localName == 'a') {
      filtered['color'] =
          '#${primary.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
      filtered['text-decoration'] = 'underline';
    }
    return filtered.isEmpty ? null : filtered;
  }

  Future<bool> _openExternal(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        _showOpenError(context);
      }
    } catch (_) {
      if (context.mounted) _showOpenError(context);
    }
    return true;
  }

  void _showOpenError(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(l10n.errorOpenLink)));
  }
}
