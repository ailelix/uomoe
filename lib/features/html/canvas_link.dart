import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/video/video_routes.dart';
import 'package:uomoe/features/video/video_source.dart';

/// Default Canvas hostname for The University of Manchester.
const String defaultCanvasHost = 'canvas.manchester.ac.uk';

/// Destination resolved from a link tapped inside Canvas content (spec §5.6).
sealed class LinkTarget {
  const LinkTarget();
}

/// Navigate in-app via `go_router` to [location].
final class AppRoute extends LinkTarget {
  const AppRoute(this.location);

  final String location;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppRoute && other.location == location);

  @override
  int get hashCode => location.hashCode;

  @override
  String toString() => 'AppRoute($location)';
}

/// Open a Canvas URL inside `/web` using an authenticated web session URL.
final class CanvasWeb extends LinkTarget {
  const CanvasWeb(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CanvasWeb && other.url == url);

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'CanvasWeb($url)';
}

/// Open a third-party `http(s)` URL in the app's own WebView (`/web`).
///
/// Canvas content links to external sites (Mentimeter, YouTube, course
/// reading lists) that do not understand Canvas authentication, so the URL is
/// passed through unchanged (ADR 0006).
final class InAppWeb extends LinkTarget {
  const InAppWeb(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is InAppWeb && other.url == url);

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'InAppWeb($url)';
}

/// Open a non-web URL (`mailto:`, `tel:`, `sms:`) with the system handler.
final class ExternalBrowser extends LinkTarget {
  const ExternalBrowser(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ExternalBrowser && other.url == url);

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'ExternalBrowser($url)';
}

/// Link is ignored (e.g. `javascript:`, `data:`, `file:`, unknown scheme, or
/// empty/fragment-only URI).
final class Ignored extends LinkTarget {
  const Ignored();

  @override
  bool operator ==(Object other) => other is Ignored;

  @override
  int get hashCode => (Ignored).hashCode;

  @override
  String toString() => 'Ignored()';
}

final RegExp _numericIdPattern = RegExp(r'^\d+$');

bool _isNumericId(String segment) => _numericIdPattern.hasMatch(segment);

/// Maps a clicked [url] (absolute or relative to `https://$canvasHost/`) to a
/// [LinkTarget] following spec §5.6.
///
/// Only `http`, `https`, and `mailto` schemes are ever opened; `javascript:`,
/// `data:`, `file:`, unknown schemes, and empty or fragment-only URIs map to
/// [Ignored].
LinkTarget linkTargetFor(
  Uri url, {
  String canvasHost = defaultCanvasHost,
  String videoBranchRoot = '/courses',
}) {
  if (!url.hasScheme) {
    // Empty or pure fragment-only references (e.g. '' or '#section') are
    // ignored rather than opening the Canvas home page.
    if (!url.hasAuthority && url.path.isEmpty && url.query.isEmpty) {
      return const Ignored();
    }
    url = Uri.https(canvasHost, '/').resolveUri(url);
  }

  final scheme = url.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    // Only hand schemes with a well-defined system handler to the OS; never
    // launch arbitrary intents from teacher-authored HTML.
    if (scheme == 'mailto' || scheme == 'tel' || scheme == 'sms') {
      return ExternalBrowser(url);
    }
    return const Ignored();
  }

  if (url.host.isEmpty) {
    return const Ignored();
  }

  final videoId = lectureVideoIdOf(url);
  if (videoId != null) {
    return AppRoute(
      videoLocation(LectureSource(videoId), branchRoot: videoBranchRoot),
    );
  }

  final studioEmbed = studioEmbedOf(url);
  if (studioEmbed != null && studioEmbed.courseId != null) {
    return AppRoute(
      videoLocation(
        StudioSource(
          courseId: studioEmbed.courseId!,
          mediaId: studioEmbed.mediaId,
          startAt: studioEmbed.startAt,
        ),
        branchRoot: videoBranchRoot,
      ),
    );
  }

  if (url.host.toLowerCase() != canvasHost.toLowerCase()) {
    return InAppWeb(url);
  }

  final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
  final route = _nativeRouteForCanvasSegments(segments);
  if (route != null) {
    return AppRoute(route);
  }

  return CanvasWeb(url);
}

String? _nativeRouteForCanvasSegments(List<String> segments) {
  // /files/:fid[/download|/preview]
  if (segments.length >= 2 &&
      segments[0] == 'files' &&
      _isNumericId(segments[1])) {
    if (segments.length == 2 ||
        (segments.length == 3 &&
            (segments[2] == 'download' || segments[2] == 'preview'))) {
      return '/files/${segments[1]}';
    }
    return null;
  }

  // /courses/:cid...
  if (segments.length < 2 ||
      segments[0] != 'courses' ||
      !_isNumericId(segments[1])) {
    return null;
  }

  final cid = segments[1];
  if (segments.length == 2) {
    return '/courses/$cid';
  }

  final section = segments[2];
  switch (section) {
    case 'pages':
      if (segments.length == 3) {
        return '/courses/$cid/pages';
      }
      if (segments.length == 4) {
        return '/courses/$cid/pages/${Uri.encodeComponent(segments[3])}';
      }
      return null;

    case 'assignments':
      if (segments.length == 3) {
        return '/courses/$cid/assignments';
      }
      if (segments.length == 4) {
        if (segments[3] == 'syllabus') {
          return '/courses/$cid/syllabus';
        }
        if (_isNumericId(segments[3])) {
          return '/courses/$cid/assignments/${segments[3]}';
        }
      }
      return null;

    case 'discussion_topics':
      if (segments.length == 3) {
        return '/courses/$cid/discussions';
      }
      if (segments.length == 4 && _isNumericId(segments[3])) {
        return '/courses/$cid/discussions/${segments[3]}';
      }
      return null;

    case 'announcements':
      if (segments.length == 3) {
        return '/courses/$cid/announcements';
      }
      return null;

    case 'files':
      if (segments.length == 3) {
        return '/courses/$cid/files';
      }
      if (segments.length >= 4 && _isNumericId(segments[3])) {
        if (segments.length == 4 ||
            (segments.length == 5 &&
                (segments[4] == 'download' || segments[4] == 'preview'))) {
          return '/files/${segments[3]}';
        }
      }
      return null;

    case 'modules':
      return segments.length == 3 ? '/courses/$cid/modules' : null;

    case 'grades':
      return segments.length == 3 ? '/courses/$cid/grades' : null;

    case 'syllabus':
      return segments.length == 3 ? '/courses/$cid/syllabus' : null;

    default:
      return null;
  }
}
