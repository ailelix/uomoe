import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/video/video_routes.dart';

/// Previous / Next module item bar shown at the bottom of course content.
///
/// Resolves the current item from [moduleItemId] or [asset] using the cached
/// module list, and stays hidden until modules are available and an item
/// matches.
class ModuleSequenceBar extends ConsumerWidget {
  const ModuleSequenceBar({
    super.key,
    required this.courseId,
    this.moduleItemId,
    this.asset,
  });

  final int courseId;
  final int? moduleItemId;
  final ModuleAsset? asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modules = ref
        .watch(courseModulesProvider(courseId))
        .asData
        ?.value
        .data;
    if (modules == null) return const SizedBox.shrink();

    final position = moduleSequenceFor(
      modules,
      courseId: courseId,
      moduleItemId: moduleItemId,
      asset: asset,
    );
    if (position == null || position.isEmpty) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final previous = position.previous;
    final next = position.next;

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          if (previous != null)
            Expanded(
              child: _SequenceButton(
                label: l10n.modulesSequencePrevious,
                item: previous,
                isNext: false,
                onTap: () => _openItem(context, ref, previous),
              ),
            ),
          if (previous != null && next != null) const SizedBox(width: 8),
          if (next != null)
            Expanded(
              child: _SequenceButton(
                label: l10n.modulesSequenceNext,
                item: next,
                isNext: true,
                onTap: () => _openItem(context, ref, next),
              ),
            ),
        ],
      ),
    );
  }

  void _openItem(BuildContext context, WidgetRef ref, ModuleItem item) {
    final target = targetForModuleItem(item, courseId: courseId);
    // Web items replace the current page and carry the bar too, like native
    // ones: stacking them on top left Back on the previous item, whose Next
    // led straight back to the same web page.
    void openWeb(LinkTarget link) => unawaited(
      openLinkTarget(
        context,
        ref,
        link,
        moduleItem: (courseId: courseId, moduleItemId: item.id),
        replace: true,
      ),
    );

    switch (target) {
      case ModuleNotTappable():
        return;

      case ModuleNativeRoute(:final location):
        final anonymous = anonymousDiscussionWebTarget(ref, location);
        if (anonymous != null) {
          openWeb(anonymous);
          return;
        }
        final destination = moduleItemLocation(
          location,
          courseId: courseId,
          moduleItemId: item.id,
        );
        // Replace so Back returns to the modules list / opening screen rather
        // than walking through every visited item.
        context.pushReplacement(
          branchAwareVideoLocation(
            destination,
            branchRoot: videoBranchRootOf(context),
          ),
        );
        return;

      case ModuleCanvasWeb(:final url):
        openWeb(CanvasWeb(url));
        return;

      case ModuleExternalBrowser(:final url):
        openWeb(InAppWeb(url));
        return;
    }
  }
}

class _SequenceButton extends StatelessWidget {
  const _SequenceButton({
    required this.label,
    required this.item,
    required this.isNext,
    required this.onTap,
  });

  final String label;
  final ModuleItem item;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(
          crossAxisAlignment: isNext
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: isNext
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: [
                if (!isNext)
                  Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                Flexible(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: isNext ? TextAlign.end : TextAlign.start,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (isNext)
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
