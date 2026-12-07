import 'package:material_ui/material_ui.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/webview/web_page.dart';

/// Builds the `/web` page from the route's `extra`: a [WebPageRequest], or a
/// bare [Uri] / URL string.
Widget buildWebRoutePage(Object? extra) {
  if (extra is WebPageRequest) {
    final module = extra.moduleItem;
    return WebPage(
      url: extra.url,
      bottomBar: module == null
          ? null
          : ModuleSequenceBar(
              courseId: module.courseId,
              moduleItemId: module.moduleItemId,
            ),
    );
  }
  final url = switch (extra) {
    Uri() => extra,
    String() => Uri.tryParse(extra),
    _ => null,
  };
  return WebPage(url: url);
}
