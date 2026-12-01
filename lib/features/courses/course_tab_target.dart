import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/html/canvas_link.dart';

/// Prefix Canvas uses for external LTI tool tabs.
const String externalToolTabPrefix = 'context_external_tool_';

/// Destination resolved from a [CourseTab] (spec §6.5).
sealed class TabTarget {
  const TabTarget();
}

/// Navigate to a native in-app route (spec §5.5).
final class NativeTab extends TabTarget {
  const NativeTab(this.location);

  final String location;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeTab && other.location == location);

  @override
  int get hashCode => location.hashCode;

  @override
  String toString() => 'NativeTab($location)';
}

/// Launch an external LTI tool via `ExternalToolsApi.launchUrlForTab`.
final class ExternalToolTab extends TabTarget {
  const ExternalToolTab(this.tabId);

  final String tabId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExternalToolTab && other.tabId == tabId);

  @override
  int get hashCode => tabId.hashCode;

  @override
  String toString() => 'ExternalToolTab($tabId)';
}

/// Open a Canvas web page via `WebSessionApi.authenticatedUrl` → `/web`.
final class WebTab extends TabTarget {
  const WebTab(this.htmlUrl);

  final Uri htmlUrl;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is WebTab && other.htmlUrl == htmlUrl);

  @override
  int get hashCode => htmlUrl.hashCode;

  @override
  String toString() => 'WebTab($htmlUrl)';
}

/// Returns visible [CourseTab]s (excluding `hidden == true`) sorted ascending
/// by `position`, preserving original relative order on ties (spec §6.5).
List<CourseTab> visibleTabs(List<CourseTab> tabs) {
  final indexed = <(int index, CourseTab tab)>[
    for (var i = 0; i < tabs.length; i++)
      if (!tabs[i].hidden) (i, tabs[i]),
  ];
  indexed.sort((a, b) {
    final posCmp = a.$2.position.compareTo(b.$2.position);
    return posCmp != 0 ? posCmp : a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

/// Maps a [CourseTab] to its [TabTarget] (spec §6.5, Review Focus 5).
///
/// Unknown tab IDs or types are never dropped: they resolve to [WebTab] with
/// [CourseTab.htmlUrl] resolved against `https://canvas.manchester.ac.uk/`,
/// falling back to `https://canvas.manchester.ac.uk/courses/$courseId`.
TabTarget targetForTab(
  CourseTab tab, {
  required int courseId,
  required String? defaultView,
}) {
  final rawId = tab.id.trim();
  final lowerId = rawId.toLowerCase();

  switch (lowerId) {
    case 'home':
      return NativeTab(_homeLocation(courseId, defaultView));
    case 'modules':
      return NativeTab('/courses/$courseId/modules');
    case 'assignments':
      return NativeTab('/courses/$courseId/assignments');
    case 'discussions':
      return NativeTab('/courses/$courseId/discussions');
    case 'announcements':
      return NativeTab('/courses/$courseId/announcements');
    case 'files':
      return NativeTab('/courses/$courseId/files');
    case 'pages':
      return NativeTab('/courses/$courseId/pages');
    case 'grades':
      return NativeTab('/courses/$courseId/grades');
    case 'syllabus':
      return NativeTab('/courses/$courseId/syllabus');
  }

  if (rawId.startsWith(externalToolTabPrefix)) {
    return ExternalToolTab(rawId);
  }

  return WebTab(_resolveTabWebUrl(tab.htmlUrl, courseId: courseId));
}

String _homeLocation(int courseId, String? defaultView) {
  return switch (defaultView?.trim().toLowerCase()) {
    'wiki' => '/courses/$courseId/pages/front_page',
    'modules' => '/courses/$courseId/modules',
    'syllabus' => '/courses/$courseId/syllabus',
    'assignments' => '/courses/$courseId/assignments',
    _ => '/courses/$courseId/modules',
  };
}

Uri _resolveTabWebUrl(String? rawHtmlUrl, {required int courseId}) {
  final fallback = Uri.https(defaultCanvasHost, '/courses/$courseId');
  final trimmed = rawHtmlUrl?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return fallback;
  }

  final parsed = Uri.tryParse(trimmed);
  if (parsed == null) {
    return fallback;
  }

  if (!parsed.hasScheme) {
    if (!parsed.hasAuthority && parsed.path.isEmpty && parsed.query.isEmpty) {
      return fallback;
    }
    return Uri.https(defaultCanvasHost, '/').resolveUri(parsed);
  }

  final scheme = parsed.scheme.toLowerCase();
  if ((scheme == 'http' || scheme == 'https') && parsed.host.isNotEmpty) {
    return parsed;
  }

  return fallback;
}

/// Identifies which tab in [tabs] corresponds to the current route [location]
/// so the two-pane list highlights the active section.
CourseTab? activeTabForLocation(
  List<CourseTab> tabs,
  String location, {
  required int courseId,
  required String? defaultView,
}) {
  final normalized = location.endsWith('/') && location.length > 1
      ? location.substring(0, location.length - 1)
      : location;

  final courseRoot = '/courses/$courseId';
  if (normalized == courseRoot) {
    return null;
  }

  // Explicit web/external tab route: /courses/:cid/tabs/:tabId
  final tabPrefix = '$courseRoot/tabs/';
  if (normalized.startsWith(tabPrefix)) {
    final tabId = Uri.decodeComponent(normalized.substring(tabPrefix.length));
    for (final tab in tabs) {
      if (tab.id == tabId) return tab;
    }
    return null;
  }

  // Exact match for the Home wiki front page takes precedence over Pages.
  final frontPagePath = '$courseRoot/pages/front_page';
  if (normalized == frontPagePath) {
    for (final tab in tabs) {
      if (tab.id.trim().toLowerCase() == 'home') {
        final target = targetForTab(
          tab,
          courseId: courseId,
          defaultView: defaultView,
        );
        if (target is NativeTab && target.location == frontPagePath) {
          return tab;
        }
      }
    }
  }

  // Prefer dedicated native section tabs (non-home) matching exact or prefix.
  CourseTab? bestSectionMatch;
  var bestSectionLen = -1;
  for (final tab in tabs) {
    if (tab.id.trim().toLowerCase() == 'home') continue;
    final target = targetForTab(
      tab,
      courseId: courseId,
      defaultView: defaultView,
    );
    if (target is! NativeTab) continue;
    if (_locationMatchesPrefix(normalized, target.location) &&
        target.location.length > bestSectionLen) {
      bestSectionMatch = tab;
      bestSectionLen = target.location.length;
    }
  }
  if (bestSectionMatch != null) {
    return bestSectionMatch;
  }

  // Fall back to `home` when its resolved route matches (e.g., course has
  // `home` with defaultView=modules and no separate `modules` tab).
  for (final tab in tabs) {
    if (tab.id.trim().toLowerCase() != 'home') continue;
    final target = targetForTab(
      tab,
      courseId: courseId,
      defaultView: defaultView,
    );
    if (target is NativeTab &&
        _locationMatchesPrefix(normalized, target.location)) {
      return tab;
    }
  }

  return null;
}

bool _locationMatchesPrefix(String location, String prefix) {
  return location == prefix || location.startsWith('$prefix/');
}
