import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'video_source.dart';

/// Shell branch roots that embed the video player.
const List<String> videoBranchRoots = [
  '/todo',
  '/courses',
  '/messages',
  '/settings',
];

/// Normalizes [root] to one of [videoBranchRoots], defaulting to `/courses`.
String normalizeVideoBranchRoot(String root) {
  final trimmed = root.length > 1 && root.endsWith('/')
      ? root.substring(0, root.length - 1)
      : root;
  return videoBranchRoots.contains(trimmed) ? trimmed : '/courses';
}

/// Returns the shell branch root that owns [location].
///
/// Unknown or root locations resolve to the courses branch.
String videoBranchRootForLocation(String location) {
  final uri = Uri.tryParse(location);
  final first = uri == null || uri.pathSegments.isEmpty
      ? null
      : uri.pathSegments.first;
  return switch (first) {
    'todo' => '/todo',
    'courses' => '/courses',
    'messages' => '/messages',
    'settings' => '/settings',
    _ => '/courses',
  };
}

/// Returns the shell branch root of the route currently shown under [context].
String videoBranchRootOf(BuildContext context) {
  return videoBranchRootForLocation(GoRouterState.of(context).uri.path);
}

/// Builds the in-branch location for [source], e.g. `/courses/video/<id>`.
String videoLocation(VideoSource source, {required String branchRoot}) {
  return '${normalizeVideoBranchRoot(branchRoot)}/${source.subRoute}';
}

/// Whether [location] is the legacy top-level video or studio path.
bool isLegacyVideoLocation(String location) {
  return location.startsWith('/video/') || location.startsWith('/studio/');
}

/// Rewrites a legacy top-level video location into [branchRoot].
///
/// Non-video locations are returned unchanged.
String branchAwareVideoLocation(
  String location, {
  required String branchRoot,
}) {
  if (!isLegacyVideoLocation(location)) return location;
  return '${normalizeVideoBranchRoot(branchRoot)}$location';
}
