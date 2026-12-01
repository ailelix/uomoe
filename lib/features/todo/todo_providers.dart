import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

/// Snapshot emitted by [todoPlannerProvider], preserving refresh status and
/// timestamps so [AsyncValueView] can show background-refresh progress and
/// offline cache age (spec §5.3, §6.9).
@immutable
class TodoFeedSnapshot {
  const TodoFeedSnapshot({
    required this.items,
    required this.isRefreshing,
    required this.startedAt,
    this.updatedAt,
  });

  final List<PlannerItem> items;
  final bool isRefreshing;
  final DateTime startedAt;
  final DateTime? updatedAt;
}

/// Computes the `(start, end)` query window for `DashboardApi.watchPlanner`
/// (spec §6.3: `now - 14 days` through `now + 28 days`).
///
/// Anchored to local calendar day boundaries (`today - 14d 00:00` to
/// `today + 29d 00:00`, covering all of the 28th day) so the request URI—and
/// therefore `core`'s cache key—remains stable throughout the day.
(DateTime start, DateTime end) plannerWindowFor(DateTime now) {
  final local = now.toLocal();
  final start = DateTime(local.year, local.month, local.day - 14);
  final end = DateTime(local.year, local.month, local.day + 29);
  return (start, end);
}

/// Stable key identifying a [PlannerItem] within the Todo list.
String todoItemKey(PlannerItem item) =>
    '${item.courseId ?? ''}:${item.plannableType}:${item.plannableId}';

/// Returns a copy of [item] with [override] replaced.
PlannerItem withPlannerOverride(PlannerItem item, PlannerOverride override) {
  return PlannerItem(
    plannableType: item.plannableType,
    plannableId: item.plannableId,
    title: item.title,
    courseId: item.courseId,
    contextName: item.contextName,
    plannableDate: item.plannableDate,
    pointsPossible: item.pointsPossible,
    htmlUrl: item.htmlUrl,
    submitted: item.submitted,
    graded: item.graded,
    needsGrading: item.needsGrading,
    dismissed: item.dismissed,
    override: override,
  );
}

class _TodoFetchOptions {
  bool forceNetwork = false;
}

final _todoFetchOptionsProvider = Provider<_TodoFetchOptions>(
  (ref) => _TodoFetchOptions(),
);

/// Watches the Canvas planner feed over `[now - 14 days, now + 28 days]`
/// (spec §5.3, §6.3).
///
/// Emits cached items immediately with `isRefreshing: true` while the stream
/// remains open waiting for network data, then updates with `isRefreshing: false`
/// when the stream completes.
final todoPlannerProvider = StreamProvider<TodoFeedSnapshot>((ref) {
  final dashboard = ref.watch(canvasClientProvider).dashboard;
  final options = ref.read(_todoFetchOptionsProvider);
  final forceNetwork = options.forceNetwork;
  options.forceNetwork = false;

  final startedAt = DateTime.now();
  final (start, end) = plannerWindowFor(startedAt);
  final source = dashboard.watchPlanner(
    start: start,
    end: end,
    forceNetwork: forceNetwork,
  );

  final controller = StreamController<TodoFeedSnapshot>();
  List<PlannerItem>? lastItems;
  DateTime? lastUpdatedAt;

  final subscription = source.listen(
    (items) {
      lastItems = items;
      lastUpdatedAt = DateTime.now();
      if (!controller.isClosed) {
        controller.add(
          TodoFeedSnapshot(
            items: items,
            isRefreshing: !forceNetwork,
            startedAt: startedAt,
            updatedAt: lastUpdatedAt,
          ),
        );
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!controller.isClosed) {
        controller.addError(error, stackTrace);
      }
    },
    onDone: () {
      if (!controller.isClosed) {
        if (lastItems != null && !forceNetwork) {
          controller.add(
            TodoFeedSnapshot(
              items: lastItems!,
              isRefreshing: false,
              startedAt: startedAt,
              updatedAt: lastUpdatedAt,
            ),
          );
        }
        controller.close();
      }
    },
  );

  ref.onDispose(() {
    subscription.cancel();
    controller.close();
  });

  return controller.stream;
});

/// Optimistic override recorded immediately after a successful
/// `markTodoComplete` call until a fresher planner fetch completes.
typedef PendingTodoOverride = ({PlannerOverride override, DateTime appliedAt});

/// Coordinates Todo write operations (`markTodoComplete`) and forced network
/// refreshes (spec §5.3, §6.3).
class TodoActionsNotifier extends Notifier<Map<String, PendingTodoOverride>> {
  @override
  Map<String, PendingTodoOverride> build() {
    ref.listen(todoPlannerProvider, (_, next) {
      final snapshot = next.asData?.value;
      if (snapshot == null || snapshot.isRefreshing || state.isEmpty) return;

      final remaining = <String, PendingTodoOverride>{
        for (final entry in state.entries)
          if (entry.value.appliedAt.isAfter(snapshot.startedAt))
            entry.key: entry.value,
      };
      if (remaining.length != state.length) {
        state = remaining;
      }
    });
    return const {};
  }

  /// Pull-to-refresh / Retry: forces a fresh network fetch of the planner feed.
  Future<void> refresh() async {
    ref.read(_todoFetchOptionsProvider).forceNetwork = true;
    ref.invalidate(todoPlannerProvider);
    try {
      await ref.read(todoPlannerProvider.future);
    } catch (_) {
      // Failure is surfaced through todoPlannerProvider / AsyncValueView.
    }
  }

  /// Marks [item] complete or incomplete on Canvas.
  ///
  /// When [applyOptimistic] is `true`, updates the local optimistic override
  /// immediately and invalidates [todoPlannerProvider]. Callers that need to
  /// finish a `Dismissible` collapse animation first may pass
  /// `applyOptimistic: false` and follow up with [commitOptimisticOverride].
  Future<PlannerOverride> markComplete(
    PlannerItem item, {
    required bool complete,
    bool applyOptimistic = true,
  }) async {
    final override = await ref
        .read(canvasClientProvider)
        .dashboard
        .markTodoComplete(item, complete: complete);
    if (applyOptimistic) {
      commitOptimisticOverride(item, override);
    }
    return override;
  }

  /// Applies [override] optimistically and invalidates [todoPlannerProvider]
  /// so the feed refreshes from Canvas.
  void commitOptimisticOverride(PlannerItem item, PlannerOverride override) {
    state = {
      ...state,
      todoItemKey(item): (override: override, appliedAt: DateTime.now()),
    };
    ref.invalidate(todoPlannerProvider);
  }
}

/// Provider for Todo mutations and pull-to-refresh actions.
final todoActionsProvider =
    NotifierProvider<TodoActionsNotifier, Map<String, PendingTodoOverride>>(
      TodoActionsNotifier.new,
    );
