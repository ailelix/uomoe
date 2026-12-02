import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/video/video_routes.dart';
import 'package:uomoe/features/video/video_source.dart';

/// Visual completion / lock state of a [ModuleItem] (spec §6.5.1).
enum ModuleItemState {
  completed,
  incomplete,
  locked,
  none,
}

/// Requirement label key for a [ModuleItem] (spec §6.5.1).
enum ModuleRequirementKey {
  none,
  completed,
  mustView,
  mustSubmit,
  mustContribute,
  minScore,
  mustMarkDone,
  required,
  lockedByPrerequisite,
  lockedBySequence,
}

/// Tap destination for a [ModuleItem] (spec §6.5.1).
sealed class ModuleItemTarget {
  const ModuleItemTarget();
}

/// Navigate to a native in-app route.
final class ModuleNativeRoute extends ModuleItemTarget {
  const ModuleNativeRoute(this.location);

  final String location;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ModuleNativeRoute && other.location == location);

  @override
  int get hashCode => location.hashCode;

  @override
  String toString() => 'ModuleNativeRoute($location)';
}

/// Open a Canvas URL via authenticated web session in `/web`.
final class ModuleCanvasWeb extends ModuleItemTarget {
  const ModuleCanvasWeb(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ModuleCanvasWeb && other.url == url);

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'ModuleCanvasWeb($url)';
}

/// Open an external URL in the system browser.
final class ModuleExternalBrowser extends ModuleItemTarget {
  const ModuleExternalBrowser(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ModuleExternalBrowser && other.url == url);

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'ModuleExternalBrowser($url)';
}

/// Item is non-tappable (e.g. `SubHeader` or missing target URL).
final class ModuleNotTappable extends ModuleItemTarget {
  const ModuleNotTappable();

  @override
  bool operator ==(Object other) => other is ModuleNotTappable;

  @override
  int get hashCode => (ModuleNotTappable).hashCode;

  @override
  String toString() => 'ModuleNotTappable()';
}

/// Returns `true` when [module] is locked either by Canvas state or by a
/// future `unlockAt` timestamp.
bool isModuleLocked(CanvasModule module, {DateTime? now}) {
  if (module.state?.toLowerCase() == 'locked') {
    return true;
  }
  final unlockAt = module.unlockAt;
  if (unlockAt != null && unlockAt.isAfter(now ?? DateTime.now())) {
    return true;
  }
  return false;
}

/// Returns `true` when [module] is completed, either via Canvas `state` or
/// because all tracked completion items in the module are completed.
bool isModuleCompleted(CanvasModule module) {
  if (module.state?.toLowerCase() == 'completed') {
    return true;
  }
  final tracked = [
    for (final item in module.items)
      if (item.completed != null) item,
  ];
  return tracked.isNotEmpty && tracked.every((item) => item.completed == true);
}

/// Returns the ID of the first incomplete unlocked module to expand by default,
/// or `null` if all modules are completed or locked (spec §6.5.1).
int? defaultExpandedModuleId(List<CanvasModule> modules, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  for (final module in modules) {
    if (!isModuleLocked(module, now: reference) && !isModuleCompleted(module)) {
      return module.id;
    }
  }
  return null;
}

/// Resolves human-readable prerequisite module names for [module] from
/// [allModules], preserving prerequisite order.
List<String> prerequisiteModuleNames(
  CanvasModule module,
  List<CanvasModule> allModules,
) {
  if (module.prerequisiteModuleIds.isEmpty) return const [];
  final byId = {for (final m in allModules) m.id: m.name};
  return [
    for (final id in module.prerequisiteModuleIds)
      if (byId[id] case final name? when name.trim().isNotEmpty) name.trim(),
  ];
}

/// Computes the [ModuleItemState] for every item in [module], accounting for
/// module-level locks and `requireSequentialProgress` (spec §6.5.1).
List<ModuleItemState> itemStatesForModule(
  CanvasModule module, {
  DateTime? now,
}) {
  final locked = isModuleLocked(module, now: now);
  final result = <ModuleItemState>[];
  var blockedBySequential = false;

  for (final item in module.items) {
    if (item.type.toLowerCase() == 'subheader') {
      result.add(ModuleItemState.none);
      continue;
    }
    if (locked || blockedBySequential) {
      result.add(ModuleItemState.locked);
      continue;
    }
    if (item.completed == true) {
      result.add(ModuleItemState.completed);
    } else if (item.completed == false) {
      result.add(ModuleItemState.incomplete);
      if (module.requireSequentialProgress) {
        blockedBySequential = true;
      }
    } else {
      result.add(ModuleItemState.none);
    }
  }

  return result;
}

/// Maps an item and its resolved [state] to a [ModuleRequirementKey] for UI
/// localization.
ModuleRequirementKey requirementKeyForItem(
  ModuleItem item, {
  required ModuleItemState state,
  required bool moduleLocked,
}) {
  if (item.type.toLowerCase() == 'subheader') {
    return ModuleRequirementKey.none;
  }
  return switch (state) {
    ModuleItemState.completed => ModuleRequirementKey.completed,
    ModuleItemState.incomplete =>
      _requirementKeyFromType(item) ?? ModuleRequirementKey.required,
    ModuleItemState.locked => moduleLocked
        ? ModuleRequirementKey.lockedByPrerequisite
        : ModuleRequirementKey.lockedBySequence,
    ModuleItemState.none =>
      _requirementKeyFromType(item) ?? ModuleRequirementKey.none,
  };
}

ModuleRequirementKey? _requirementKeyFromType(ModuleItem item) {
  return switch (item.requirementType?.trim().toLowerCase()) {
    'must_view' => ModuleRequirementKey.mustView,
    'must_submit' => ModuleRequirementKey.mustSubmit,
    'must_contribute' => ModuleRequirementKey.mustContribute,
    'min_score' =>
      item.requirementMinScore != null ? ModuleRequirementKey.minScore : null,
    'must_mark_done' => ModuleRequirementKey.mustMarkDone,
    _ => null,
  };
}

/// Resolves the tap target for a [ModuleItem] per spec §6.5.1.
ModuleItemTarget targetForModuleItem(
  ModuleItem item, {
  required int courseId,
}) {
  final type = item.type.trim().toLowerCase();
  switch (type) {
    case 'subheader':
      return const ModuleNotTappable();

    case 'page':
      final slug = item.pageUrl?.trim();
      if (slug != null && slug.isNotEmpty) {
        return ModuleNativeRoute(
          '/courses/$courseId/pages/${Uri.encodeComponent(slug)}',
        );
      }
      return _webFallback(item.htmlUrl);

    case 'file':
      if (item.contentId != null) {
        return ModuleNativeRoute('/files/${item.contentId}');
      }
      return _webFallback(item.htmlUrl);

    case 'assignment':
      if (item.contentId != null) {
        return ModuleNativeRoute(
          '/courses/$courseId/assignments/${item.contentId}',
        );
      }
      return _webFallback(item.htmlUrl);

    case 'discussion':
      if (item.contentId != null) {
        return ModuleNativeRoute(
          '/courses/$courseId/discussions/${item.contentId}',
        );
      }
      return _webFallback(item.htmlUrl);

    case 'quiz':
      return _webFallback(item.htmlUrl);

    case 'externaltool':
      final url = _resolveHttpUri(item.externalUrl ?? item.htmlUrl);
      if (url != null) {
        final embed = studioEmbedOf(url);
        if (embed != null) {
          return ModuleNativeRoute(
            videoLocation(
              StudioSource(
                courseId: embed.courseId ?? courseId,
                mediaId: embed.mediaId,
                startAt: embed.startAt,
              ),
              branchRoot: '/courses',
            ),
          );
        }
      }
      return _webFallback(item.htmlUrl ?? item.externalUrl);

    case 'externalurl':
      final url = _resolveHttpUri(item.externalUrl ?? item.htmlUrl);
      if (url == null) return const ModuleNotTappable();
      final videoId = lectureVideoIdOf(url);
      if (videoId != null) {
        return ModuleNativeRoute(
          videoLocation(LectureSource(videoId), branchRoot: '/courses'),
        );
      }
      return ModuleExternalBrowser(url);

    default:
      return _webFallback(item.htmlUrl);
  }
}

ModuleItemTarget _webFallback(Uri? raw) {
  final resolved = _resolveCanvasUri(raw);
  return resolved != null ? ModuleCanvasWeb(resolved) : const ModuleNotTappable();
}

Uri? _resolveCanvasUri(Uri? uri) {
  if (uri == null) return null;
  if (!uri.hasScheme) {
    if (!uri.hasAuthority && uri.path.isEmpty && uri.query.isEmpty) {
      return null;
    }
    return Uri.https(defaultCanvasHost, '/').resolveUri(uri);
  }
  final scheme = uri.scheme.toLowerCase();
  if ((scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty) {
    return uri;
  }
  return null;
}

Uri? _resolveHttpUri(Uri? uri) {
  if (uri == null) return null;
  if (!uri.hasScheme) return null;
  final scheme = uri.scheme.toLowerCase();
  if ((scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty) {
    return uri;
  }
  return null;
}

/// Pins front page(s) first while preserving the existing order of other pages
/// (spec §6.5).
List<CanvasPageSummary> sortPagesWithFrontPageFirst(
  List<CanvasPageSummary> pages,
) {
  return [
    for (final page in pages)
      if (page.frontPage) page,
    for (final page in pages)
      if (!page.frontPage) page,
  ];
}

/// Sorts announcements newest first by [Announcement.postedAt], placing
/// undated announcements last while preserving relative order on ties.
List<Announcement> sortAnnouncementsNewestFirst(
  List<Announcement> announcements,
) {
  final indexed = <(int index, Announcement item)>[
    for (var i = 0; i < announcements.length; i++) (i, announcements[i]),
  ];
  indexed.sort((a, b) {
    final dateA = a.$2.postedAt;
    final dateB = b.$2.postedAt;
    if (dateA == null && dateB == null) return a.$1.compareTo(b.$1);
    if (dateA == null) return 1;
    if (dateB == null) return -1;
    final cmp = dateB.compareTo(dateA);
    return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

/// Returns `true` when [announcement] has not been marked as read
/// (matching Plan Task 13: `readState != 'read'`).
bool isAnnouncementUnread(Announcement announcement) {
  return announcement.readState != 'read';
}
