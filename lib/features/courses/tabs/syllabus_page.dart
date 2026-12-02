import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Syllabus tab rendering `syllabus_body` via [CanvasHtml]
/// (spec §6.5, §6.10).
class SyllabusPage extends ConsumerStatefulWidget {
  const SyllabusPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<SyllabusPage> createState() => _SyllabusPageState();
}

class _SyllabusPageState extends ConsumerState<SyllabusPage> {
  bool _openingInBrowser = false;

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshSyllabus(widget.courseId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _openInBrowser() async {
    if (_openingInBrowser) return;
    setState(() => _openingInBrowser = true);
    try {
      final url = Uri.https(
        defaultCanvasHost,
        '/courses/${widget.courseId}/assignments/syllabus',
      );
      await openLinkTarget(context, ref, CanvasWeb(url));
    } finally {
      if (mounted) {
        setState(() => _openingInBrowser = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final syllabusAsync = ref.watch(courseSyllabusProvider(widget.courseId));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = syllabusAsync.hasValue ? syllabusAsync.requireValue : null;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshSyllabus(widget.courseId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeSyllabus),
        actions: [
          RefreshButton(onRefresh: handleRefresh),
          IconButton(
            tooltip: l10n.openInBrowser,
            onPressed: _openingInBrowser
                ? null
                : () => unawaited(_openInBrowser()),
            icon: _openingInBrowser
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.open_in_browser),
          ),
        ],
      ),
      body: AsyncValueView<StreamSnapshot<String?>>(
        value: syllabusAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final body = feed.data?.trim();

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: body == null || body.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.menu_book_outlined,
                          message: l10n.syllabusEmpty,
                        ),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: CanvasHtml(
                      html: feed.data!,
                      courseId: widget.courseId,
                    ),
                  ),
          );
        },
      ),
    );
  }
}
