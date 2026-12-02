import 'package:flutter/foundation.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';

/// Identifies a course asset when its module item id is not known.
@immutable
class ModuleAsset {
  const ModuleAsset({required this.type, this.pageUrl, this.contentId});

  /// Canvas module item type, e.g. `page`, `assignment`, `discussion`, `file`.
  final String type;

  /// Page slug for `page` items.
  final String? pageUrl;

  /// Canvas content id for assignment, discussion, and file items.
  final int? contentId;
}

/// Previous and next tappable items around a module item.
@immutable
class ModuleSequencePosition {
  const ModuleSequencePosition({this.previous, this.next});

  final ModuleItem? previous;
  final ModuleItem? next;

  bool get isEmpty => previous == null && next == null;
}

/// Flattens all module items in order, skipping subheaders and items without a
/// tap target.
List<ModuleItem> moduleSequenceItems(
  List<CanvasModule> modules, {
  required int courseId,
}) {
  return [
    for (final module in modules)
      for (final item in module.items)
        if (!_isSkipped(item, courseId: courseId)) item,
  ];
}

/// Resolves the previous/next items around [moduleItemId], or around a single
/// [asset] match when no explicit item id is available.
///
/// Returns `null` when the item is not found or an asset fallback matches more
/// than one item.
ModuleSequencePosition? moduleSequenceFor(
  List<CanvasModule> modules, {
  required int courseId,
  int? moduleItemId,
  ModuleAsset? asset,
}) {
  if (moduleItemId == null && asset == null) return null;

  final items = moduleSequenceItems(modules, courseId: courseId);
  final int index;
  if (moduleItemId != null) {
    index = items.indexWhere((item) => item.id == moduleItemId);
    if (index < 0) return null;
  } else {
    final matches = <int>[
      for (var i = 0; i < items.length; i++)
        if (_matchesAsset(items[i], asset!)) i,
    ];
    if (matches.length != 1) return null;
    index = matches.single;
  }

  return ModuleSequencePosition(
    previous: index > 0 ? items[index - 1] : null,
    next: index < items.length - 1 ? items[index + 1] : null,
  );
}

/// Appends `module_item_id` (and `course_id` when the route path does not
/// already contain it) to a native module item [location].
String moduleItemLocation(
  String location, {
  required int courseId,
  required int moduleItemId,
}) {
  final uri = Uri.parse(location);
  final segments = uri.pathSegments;
  final hasCourseInPath =
      segments.length >= 2 &&
      segments[0] == 'courses' &&
      int.tryParse(segments[1]) == courseId;
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          'module_item_id': '$moduleItemId',
          if (!hasCourseInPath) 'course_id': '$courseId',
        },
      )
      .toString();
}

bool _isSkipped(ModuleItem item, {required int courseId}) {
  if (item.type.trim().toLowerCase() == 'subheader') return true;
  return targetForModuleItem(item, courseId: courseId) is ModuleNotTappable;
}

bool _matchesAsset(ModuleItem item, ModuleAsset asset) {
  final type = asset.type.trim().toLowerCase();
  if (item.type.trim().toLowerCase() != type) return false;
  return switch (type) {
    'page' => asset.pageUrl != null &&
        item.pageUrl?.trim() == asset.pageUrl!.trim(),
    'assignment' || 'discussion' || 'file' =>
      asset.contentId != null && item.contentId == asset.contentId,
    _ => false,
  };
}
