import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/html/canvas_link.dart';

/// Whether [topic] is an anonymous Canvas discussion.
///
/// Canvas answers 404 from the normal discussion API for these topics, so the
/// app opens the web page instead, matching the official apps.
bool isAnonymousDiscussion(DiscussionTopic topic) =>
    topic.anonymousState != null;

/// Builds the Canvas web URL for [topicId].
///
/// Prefers the API's `html_url` (which keeps group/section paths intact) and
/// falls back to the standard course path. `embed=true` hides the Canvas
/// chrome, matching the official iOS/Android discussion WebViews; other query
/// parameters are preserved.
Uri discussionWebUrl({
  required int courseId,
  required int topicId,
  Uri? htmlUrl,
}) {
  final source = htmlUrl != null && htmlUrl.hasScheme && htmlUrl.host.isNotEmpty
      ? htmlUrl
      : Uri.https(
          defaultCanvasHost,
          '/courses/$courseId/discussion_topics/$topicId',
        );
  if (source.host.toLowerCase() != defaultCanvasHost) return source;
  return source.replace(
    queryParameters: {...source.queryParameters, 'embed': 'true'},
  );
}

/// Parses an app route like `/courses/42/discussions/77`.
({int courseId, int topicId})? discussionRouteKey(String location) {
  final uri = Uri.tryParse(location);
  if (uri == null) return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 4 ||
      segments[0] != 'courses' ||
      segments[2] != 'discussions') {
    return null;
  }
  final courseId = int.tryParse(segments[1]);
  final topicId = int.tryParse(segments[3]);
  if (courseId == null || topicId == null) return null;
  return (courseId: courseId, topicId: topicId);
}

/// The topic from the already-loaded discussion list, if present.
DiscussionTopic? cachedDiscussionTopic(
  WidgetRef ref,
  int courseId,
  int topicId,
) {
  final feed = ref.read(courseDiscussionsFirstPageProvider(courseId)).value;
  return feed?.data.items.where((t) => t.id == topicId).firstOrNull;
}

/// If [location] points at a discussion topic whose cached list entry is
/// anonymous, returns a [CanvasWeb] target for its web page.
///
/// Callers fall back to the native route when no cached entry is available;
/// the detail page then handles the 404 by redirecting to the web view.
CanvasWeb? anonymousDiscussionWebTarget(WidgetRef ref, String location) {
  final key = discussionRouteKey(location);
  if (key == null) return null;
  final topic = cachedDiscussionTopic(ref, key.courseId, key.topicId);
  if (topic == null || !isAnonymousDiscussion(topic)) return null;
  return CanvasWeb(
    discussionWebUrl(
      courseId: key.courseId,
      topicId: key.topicId,
      htmlUrl: topic.htmlUrl,
    ),
  );
}
