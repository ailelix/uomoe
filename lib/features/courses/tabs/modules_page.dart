import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_detail_shell.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/courses/tabs/modules_logic.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';
import 'package:uomoe/shared/state_views.dart';

/// Course Modules tab implementing spec §6.5.1:
/// collapsible modules with only the first incomplete module expanded by
/// default, locked module indicators (unlock date and prerequisite names),
/// item completion icons, requirement labels, and item-type navigation.
class ModulesPage extends ConsumerStatefulWidget {
  const ModulesPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<ModulesPage> createState() => _ModulesPageState();
}

class _ModulesPageState extends ConsumerState<ModulesPage> {
  Set<int>? _expandedIds;
  int? _openingItemId;

  @override
  void didUpdateWidget(covariant ModulesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId) {
      _expandedIds = null;
      _openingItemId = null;
    }
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(courseDetailActionsProvider.notifier)
          .refreshModules(widget.courseId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Set<int> _resolvedExpandedIds(List<CanvasModule> modules, DateTime now) {
    if (_expandedIds != null) return _expandedIds!;
    final defaultId = defaultExpandedModuleId(modules, now: now);
    _expandedIds = defaultId != null ? <int>{defaultId} : <int>{};
    return _expandedIds!;
  }

  void _toggleModule(int moduleId, Set<int> current) {
    setState(() {
      final next = Set<int>.of(current);
      if (!next.add(moduleId)) {
        next.remove(moduleId);
      }
      _expandedIds = next;
    });
  }

  Future<void> _onTapItem(ModuleItem item, ModuleItemTarget target) async {
    if (_openingItemId != null) return;
    // Web items get the module Previous / Next bar like native ones.
    final moduleItem = (courseId: widget.courseId, moduleItemId: item.id);

    switch (target) {
      case ModuleNotTappable():
        return;

      case ModuleNativeRoute(:final location):
        final anonymous = anonymousDiscussionWebTarget(ref, location);
        if (anonymous != null) {
          setState(() => _openingItemId = item.id);
          try {
            await openLinkTarget(
              context,
              ref,
              anonymous,
              moduleItem: moduleItem,
            );
          } finally {
            if (mounted) {
              setState(() => _openingItemId = null);
            }
          }
          return;
        }
        unawaited(
          context.push(
            moduleItemLocation(
              location,
              courseId: widget.courseId,
              moduleItemId: item.id,
            ),
          ),
        );
        return;

      case ModuleCanvasWeb(:final url):
        setState(() => _openingItemId = item.id);
        try {
          await openLinkTarget(
            context,
            ref,
            CanvasWeb(url),
            moduleItem: moduleItem,
          );
        } finally {
          if (mounted) {
            setState(() => _openingItemId = null);
          }
        }
        return;

      case ModuleExternalBrowser(:final url):
        setState(() => _openingItemId = item.id);
        try {
          await openLinkTarget(
            context,
            ref,
            InAppWeb(url),
            moduleItem: moduleItem,
          );
        } finally {
          if (mounted) {
            setState(() => _openingItemId = null);
          }
        }
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTwoPane = CourseDetailPaneScope.isTwoPaneOf(context);
    final modulesAsync = ref.watch(courseModulesProvider(widget.courseId));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = modulesAsync.hasValue ? modulesAsync.requireValue : null;

    Future<void> handleRefresh() {
      return ref
          .read(courseDetailActionsProvider.notifier)
          .refreshModules(widget.courseId);
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isTwoPane,
        title: Text(l10n.routeModules),
        actions: [RefreshButton(onRefresh: handleRefresh)],
      ),
      body: AsyncValueView<StreamSnapshot<List<CanvasModule>>>(
        value: modulesAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final modules = feed.data;
          final now = DateTime.now();
          final expandedIds = _resolvedExpandedIds(modules, now);

          return PlatformRefresh(
            onRefresh: handleRefresh,
            child: modules.isEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: EmptyState(
                          icon: Icons.view_module_outlined,
                          message: l10n.modulesEmpty,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    itemCount: modules.length,
                    itemBuilder: (context, index) {
                      final module = modules[index];
                      return _ModuleCard(
                        courseId: widget.courseId,
                        module: module,
                        allModules: modules,
                        now: now,
                        expanded: expandedIds.contains(module.id),
                        openingItemId: _openingItemId,
                        onToggle: () => _toggleModule(module.id, expandedIds),
                        onTapItem: _onTapItem,
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.courseId,
    required this.module,
    required this.allModules,
    required this.now,
    required this.expanded,
    required this.openingItemId,
    required this.onToggle,
    required this.onTapItem,
  });

  final int courseId;
  final CanvasModule module;
  final List<CanvasModule> allModules;
  final DateTime now;
  final bool expanded;
  final int? openingItemId;
  final VoidCallback onToggle;
  final Future<void> Function(ModuleItem item, ModuleItemTarget target)
  onTapItem;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final locked = isModuleLocked(module, now: now);
    final completed = !locked && isModuleCompleted(module);
    final prereqs = prerequisiteModuleNames(module, allModules);
    final hasFutureUnlock =
        module.unlockAt != null && module.unlockAt!.isAfter(now);

    final lockNotes = <String>[
      if (hasFutureUnlock)
        l10n.modulesUnlocksAt(_formatDateTime(module.unlockAt!, now, locale)),
      if (prereqs.isNotEmpty) l10n.modulesRequires(prereqs.join(', ')),
    ];

    final itemStates = itemStatesForModule(module, now: now);

    final headerIcon = locked
        ? Icon(Icons.lock_outline, size: 20, color: colorScheme.outline)
        : (completed
              ? Icon(Icons.check_circle, size: 20, color: colorScheme.primary)
              : null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card.outlined(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: locked ? colorScheme.surfaceContainerLow : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    if (headerIcon != null) ...[
                      headerIcon,
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            module.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: locked
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                            ),
                          ),
                          if (lockNotes.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            for (final note in lockNotes)
                              Text(
                                note,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded && module.items.isNotEmpty) ...[
              const Divider(height: 1),
              for (var i = 0; i < module.items.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 56),
                _ModuleItemRow(
                  courseId: courseId,
                  item: module.items[i],
                  state: itemStates[i],
                  moduleLocked: locked,
                  now: now,
                  isOpening: openingItemId == module.items[i].id,
                  onTap: onTapItem,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ModuleItemRow extends StatelessWidget {
  const _ModuleItemRow({
    required this.courseId,
    required this.item,
    required this.state,
    required this.moduleLocked,
    required this.now,
    required this.isOpening,
    required this.onTap,
  });

  final int courseId;
  final ModuleItem item;
  final ModuleItemState state;
  final bool moduleLocked;
  final DateTime now;
  final bool isOpening;
  final Future<void> Function(ModuleItem item, ModuleItemTarget target) onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final indentPx = item.indent.clamp(0, 4) * 16.0;
    final isSubHeader = item.type.trim().toLowerCase() == 'subheader';

    if (isSubHeader) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16 + indentPx, 12, 16, 8),
        child: Text(
          item.title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: moduleLocked
                ? colorScheme.outline
                : colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final target = targetForModuleItem(item, courseId: courseId);
    final isLocked = state == ModuleItemState.locked;
    final canTap = !isLocked && target is! ModuleNotTappable;

    final reqKey = requirementKeyForItem(
      item,
      state: state,
      moduleLocked: moduleLocked,
    );
    final reqLabel = _requirementLabel(l10n, reqKey, item.requirementMinScore);

    final metaParts = <String>[
      ?reqLabel,
      if (item.dueAt != null)
        l10n.modulesItemDue(_formatDateTime(item.dueAt!, now, locale)),
      if (item.pointsPossible != null)
        l10n.modulesItemPoints(_formatPoints(item.pointsPossible!)),
    ];

    final leadingIcon = switch (state) {
      ModuleItemState.completed => Icon(
        Icons.check_circle,
        color: colorScheme.primary,
      ),
      ModuleItemState.incomplete => Icon(
        Icons.radio_button_unchecked,
        color: colorScheme.onSurfaceVariant,
      ),
      ModuleItemState.locked => Icon(Icons.lock, color: colorScheme.outline),
      ModuleItemState.none => Icon(
        _iconForItem(item, target),
        color: colorScheme.onSurfaceVariant,
      ),
    };

    Widget? trailing;
    if (isOpening) {
      trailing = const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (canTap &&
        (target is ModuleCanvasWeb || target is ModuleExternalBrowser)) {
      trailing = Icon(
        Icons.open_in_new,
        size: 18,
        color: colorScheme.onSurfaceVariant,
      );
    }

    final tile = ListTile(
      contentPadding: EdgeInsets.fromLTRB(16 + indentPx, 2, 16, 2),
      leading: leadingIcon,
      title: Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: isLocked ? TextStyle(color: colorScheme.onSurfaceVariant) : null,
      ),
      subtitle: metaParts.isNotEmpty
          ? Text(
              metaParts.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: trailing,
      enabled: canTap,
      onTap: canTap ? () => unawaited(onTap(item, target)) : null,
    );

    return isLocked ? Opacity(opacity: 0.65, child: tile) : tile;
  }
}

String? _requirementLabel(
  AppLocalizations l10n,
  ModuleRequirementKey key,
  double? minScore,
) {
  return switch (key) {
    ModuleRequirementKey.none => null,
    ModuleRequirementKey.completed => l10n.modulesItemCompleted,
    ModuleRequirementKey.mustView => l10n.modulesItemMustView,
    ModuleRequirementKey.mustSubmit => l10n.modulesItemMustSubmit,
    ModuleRequirementKey.mustContribute => l10n.modulesItemMustContribute,
    ModuleRequirementKey.minScore =>
      minScore != null
          ? l10n.modulesItemMinScore(_formatPoints(minScore))
          : l10n.modulesItemRequired,
    ModuleRequirementKey.mustMarkDone => l10n.modulesItemMustMarkDone,
    ModuleRequirementKey.required => l10n.modulesItemRequired,
    ModuleRequirementKey.lockedByPrerequisite => l10n.modulesItemLocked,
    ModuleRequirementKey.lockedBySequence => l10n.modulesItemLockedSequence,
  };
}

IconData _iconForItem(ModuleItem item, ModuleItemTarget target) {
  final normalized = item.type.trim().toLowerCase();
  if ((normalized == 'externalurl' || normalized == 'externaltool') &&
      target is ModuleNativeRoute) {
    return Icons.play_circle_outline;
  }
  return switch (normalized) {
    'page' => Icons.article_outlined,
    'file' => Icons.insert_drive_file_outlined,
    'assignment' => Icons.assignment_outlined,
    'discussion' => Icons.forum_outlined,
    'quiz' => Icons.quiz_outlined,
    'externaltool' => Icons.extension_outlined,
    'externalurl' => Icons.link,
    _ => Icons.description_outlined,
  };
}

String _formatDateTime(DateTime utc, DateTime now, String locale) {
  final local = utc.toLocal();
  if (local.year == now.year) {
    return DateFormat.MMMd(locale).add_Hm().format(local);
  }
  return DateFormat.yMMMd(locale).add_Hm().format(local);
}

String _formatPoints(double points) {
  return points == points.roundToDouble()
      ? points.round().toString()
      : points.toStringAsFixed(1);
}
