import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';

/// Key identifying a single assignment within a course.
typedef CourseAssignmentKey = ({int courseId, int assignmentId});

Stream<StreamSnapshot<T>> _wrapRefreshStream<T>(
  Stream<T> source, {
  required bool forceNetwork,
  required void Function(void Function()) onDispose,
}) {
  final controller = StreamController<StreamSnapshot<T>>();
  var hasValue = false;
  late T lastValue;
  DateTime? lastUpdatedAt;

  final subscription = source.listen(
    (value) {
      hasValue = true;
      lastValue = value;
      lastUpdatedAt = DateTime.now();
      if (!controller.isClosed) {
        controller.add(
          StreamSnapshot<T>(
            data: value,
            isRefreshing: !forceNetwork,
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
        if (hasValue && !forceNetwork) {
          controller.add(
            StreamSnapshot<T>(
              data: lastValue,
              isRefreshing: false,
              updatedAt: lastUpdatedAt,
            ),
          );
        }
        controller.close();
      }
    },
  );

  onDispose(() {
    subscription.cancel();
    controller.close();
  });

  return controller.stream;
}

final _courseAssignmentsForceNetworkProvider = Provider<Set<int>>(
  (ref) => <int>{},
);
final _assignmentDetailForceNetworkProvider =
    Provider<Set<CourseAssignmentKey>>((ref) => <CourseAssignmentKey>{});
final _mySubmissionForceNetworkProvider = Provider<Set<CourseAssignmentKey>>(
  (ref) => <CourseAssignmentKey>{},
);

/// Watches all assignments (with embedded submissions) for [courseId]
/// (spec §6.5).
final courseAssignmentsProvider =
    StreamProvider.family<StreamSnapshot<List<Assignment>>, int>((
      ref,
      courseId,
    ) {
      final assignments = ref.watch(canvasClientProvider).assignments;
      final forceNetwork = ref
          .read(_courseAssignmentsForceNetworkProvider)
          .remove(courseId);
      return _wrapRefreshStream(
        assignments.watchAssignments(courseId, forceNetwork: forceNetwork),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches a single assignment's details (spec §6.5.2).
final assignmentDetailProvider =
    StreamProvider.family<StreamSnapshot<Assignment>, CourseAssignmentKey>((
      ref,
      key,
    ) {
      final assignments = ref.watch(canvasClientProvider).assignments;
      final forceNetwork = ref
          .read(_assignmentDetailForceNetworkProvider)
          .remove(key);
      return _wrapRefreshStream(
        assignments.watchAssignment(
          key.courseId,
          key.assignmentId,
          forceNetwork: forceNetwork,
        ),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Watches the current user's submission (including comments and history) for
/// an assignment (spec §6.5.2).
final mySubmissionProvider =
    StreamProvider.family<StreamSnapshot<Submission>, CourseAssignmentKey>((
      ref,
      key,
    ) {
      final assignments = ref.watch(canvasClientProvider).assignments;
      final forceNetwork = ref
          .read(_mySubmissionForceNetworkProvider)
          .remove(key);
      return _wrapRefreshStream(
        assignments.watchMySubmission(
          key.courseId,
          key.assignmentId,
          forceNetwork: forceNetwork,
        ),
        forceNetwork: forceNetwork,
        onDispose: ref.onDispose,
      );
    });

/// Coordinates forced network refreshes and submission writes for assignments
/// (spec §5.3, §6.5.2).
class AssignmentsActionsNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> refreshList(int courseId) async {
    ref.read(_courseAssignmentsForceNetworkProvider).add(courseId);
    ref.invalidate(courseAssignmentsProvider(courseId));
    try {
      await ref.read(courseAssignmentsProvider(courseId).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<void> refreshDetail(int courseId, int assignmentId) async {
    final key = (courseId: courseId, assignmentId: assignmentId);
    ref.read(_assignmentDetailForceNetworkProvider).add(key);
    ref.read(_mySubmissionForceNetworkProvider).add(key);
    ref.invalidate(assignmentDetailProvider(key));
    ref.invalidate(mySubmissionProvider(key));

    await Future.wait([
      ref.read(assignmentDetailProvider(key).future).catchError((_) {
        return StreamSnapshot<Assignment>(
          data: Assignment(id: assignmentId, name: ''),
          isRefreshing: false,
        );
      }),
      ref.read(mySubmissionProvider(key).future).catchError((_) {
        return const StreamSnapshot<Submission>(
          data: Submission(id: 0),
          isRefreshing: false,
        );
      }),
    ]);
  }

  Future<void> refreshSubmissions(int courseId, int assignmentId) async {
    final key = (courseId: courseId, assignmentId: assignmentId);
    ref.read(_mySubmissionForceNetworkProvider).add(key);
    ref.invalidate(mySubmissionProvider(key));
    try {
      await ref.read(mySubmissionProvider(key).future);
    } catch (_) {
      // Failure is surfaced through AsyncValueView.
    }
  }

  Future<Submission> submitText(
    int courseId,
    int assignmentId,
    String html,
  ) async {
    final submission = await ref
        .read(canvasClientProvider)
        .assignments
        .submitText(courseId, assignmentId, html);
    _invalidateAfterSubmit(courseId, assignmentId);
    return submission;
  }

  Future<Submission> submitUrl(
    int courseId,
    int assignmentId,
    Uri url,
  ) async {
    final submission = await ref
        .read(canvasClientProvider)
        .assignments
        .submitUrl(courseId, assignmentId, url);
    _invalidateAfterSubmit(courseId, assignmentId);
    return submission;
  }

  Future<Submission> submitFiles(
    int courseId,
    int assignmentId,
    List<UploadSource> files,
  ) async {
    final submission = await ref
        .read(canvasClientProvider)
        .assignments
        .submitFiles(courseId, assignmentId, files);
    _invalidateAfterSubmit(courseId, assignmentId);
    return submission;
  }

  void _invalidateAfterSubmit(int courseId, int assignmentId) {
    final key = (courseId: courseId, assignmentId: assignmentId);
    ref.read(_assignmentDetailForceNetworkProvider).add(key);
    ref.read(_mySubmissionForceNetworkProvider).add(key);
    ref.read(_courseAssignmentsForceNetworkProvider).add(courseId);
    ref.invalidate(assignmentDetailProvider(key));
    ref.invalidate(mySubmissionProvider(key));
    ref.invalidate(courseAssignmentsProvider(courseId));
  }
}

/// Provider for assignment refresh and submission actions.
final assignmentsActionsProvider =
    NotifierProvider<AssignmentsActionsNotifier, void>(
      AssignmentsActionsNotifier.new,
    );
