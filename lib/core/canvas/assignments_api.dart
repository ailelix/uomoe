import '../common/errors.dart';
import 'canvas_http.dart';
import 'file_upload.dart';
import 'models/assignment.dart';
import 'models/json_helpers.dart';
import 'models/submission.dart';

class AssignmentsApi {
  AssignmentsApi(this._http, this._uploader);

  final CanvasHttp _http;
  final CanvasFileUploader _uploader;

  Stream<List<Assignment>> watchAssignments(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watchAll(
      'courses/$courseId/assignments',
      Assignment.fromJson,
      query: const {
        'include[]': 'submission',
        'order_by': 'due_at',
      },
      forceNetwork: forceNetwork,
    );
  }

  Stream<Assignment> watchAssignment(
    int courseId,
    int assignmentId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'courses/$courseId/assignments/$assignmentId',
      (json) => Assignment.fromJson(asJsonMap(json)),
      query: const {'include[]': 'submission'},
      forceNetwork: forceNetwork,
    );
  }

  Stream<Submission> watchMySubmission(
    int courseId,
    int assignmentId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'courses/$courseId/assignments/$assignmentId/submissions/self',
      (json) => Submission.fromJson(asJsonMap(json)),
      query: const {
        'include[]': [
          'submission_comments',
          'rubric_assessment',
          'submission_history',
        ],
      },
      forceNetwork: forceNetwork,
    );
  }

  Future<Submission> submitText(
    int courseId,
    int assignmentId,
    String html,
  ) {
    return _http.send(
      'POST',
      'courses/$courseId/assignments/$assignmentId/submissions',
      (json) => Submission.fromJson(asJsonMap(json)),
      data: {
        'submission': {
          'submission_type': 'online_text_entry',
          'body': html,
        },
      },
      invalidates: ['courses/$courseId/assignments', 'planner/'],
    );
  }

  Future<Submission> submitUrl(
    int courseId,
    int assignmentId,
    Uri url,
  ) {
    return _http.send(
      'POST',
      'courses/$courseId/assignments/$assignmentId/submissions',
      (json) => Submission.fromJson(asJsonMap(json)),
      data: {
        'submission': {
          'submission_type': 'online_url',
          'url': url.toString(),
        },
      },
      invalidates: ['courses/$courseId/assignments', 'planner/'],
    );
  }

  Future<Submission> submitFiles(
    int courseId,
    int assignmentId,
    List<UploadSource> files,
  ) async {
    final fileIds = <int>[];
    for (final file in files) {
      final id = await _uploader.upload(
        'courses/$courseId/assignments/$assignmentId/submissions/self/files',
        file,
      );
      fileIds.add(id);
    }

    return _http.send(
      'POST',
      'courses/$courseId/assignments/$assignmentId/submissions',
      (json) => Submission.fromJson(asJsonMap(json)),
      data: {
        'submission': {
          'submission_type': 'online_upload',
          'file_ids': fileIds,
        },
      },
      invalidates: ['courses/$courseId/assignments', 'planner/'],
    );
  }

  Future<Uri> externalToolLaunchUrl({
    required int courseId,
    required Assignment assignment,
  }) {
    final Map<String, Object?> query;
    if (assignment.quizId != null && !assignment.isExternalTool) {
      query = {
        'url':
            'https://canvas.manchester.ac.uk/courses/$courseId/quizzes/${assignment.quizId}',
      };
    } else {
      query = {
        'launch_type': 'assessment',
        'assignment_id': assignment.id,
        if (assignment.externalToolUrl != null)
          'url': assignment.externalToolUrl.toString(),
      };
    }

    return _http.getNetworkOnly(
      'courses/$courseId/external_tools/sessionless_launch',
      (json) {
        final map = asJsonMap(json);
        final rawUrl = map['url'];
        if (rawUrl is! String || rawUrl.isEmpty) {
          throw const ServiceFailureException(
            'Missing launch URL from external tool',
          );
        }
        return Uri.parse(rawUrl);
      },
      query: query,
    );
  }
}
