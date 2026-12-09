import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens an `http` or `https` [uri] in the external system browser.
Future<void> openExternalHttpUrl(Uri uri) async {
  if (uri.scheme != 'http' && uri.scheme != 'https') return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Best-effort external browser launch.
  }
}

/// Renders GitHub release-note HTML with themed links that open externally.
class ReleaseNotesHtml extends StatelessWidget {
  const ReleaseNotesHtml({super.key, required this.html});

  final String html;

  Future<bool> _onTapUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    await openExternalHttpUrl(uri);
    return true;
  }

  Map<String, String>? _linkStyle(dom.Element element, Color primary) {
    if (element.localName != 'a') return null;
    final hex = primary.toARGB32().toRadixString(16).padLeft(8, '0');
    return {'color': '#${hex.substring(2)}', 'text-decoration': 'underline'};
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SelectionArea(
      child: HtmlWidget(
        html,
        textStyle: theme.textTheme.bodyMedium,
        customStylesBuilder: (element) =>
            _linkStyle(element, theme.colorScheme.primary),
        onTapUrl: _onTapUrl,
      ),
    );
  }
}
