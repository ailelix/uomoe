import '../common/paged.dart';
import 'canvas_http.dart';
import 'models/discussion.dart';
import 'models/json_helpers.dart';

class DiscussionsApi {
  DiscussionsApi(this._http);

  final CanvasHttp _http;

  Stream<Paged<DiscussionTopic>> watchTopics(
    int courseId, {
    bool forceNetwork = false,
  }) {
    return _http.watchPage(
      'courses/$courseId/discussion_topics',
      DiscussionTopic.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<DiscussionTopic>> watchNextTopics(
    PageCursor cursor, {
    bool forceNetwork = false,
  }) {
    return _http.watchNextPage(
      cursor,
      DiscussionTopic.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<DiscussionTopic> watchTopic(
    int courseId,
    int topicId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'courses/$courseId/discussion_topics/$topicId',
      (json) => DiscussionTopic.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Stream<DiscussionThread> watchThread(
    int courseId,
    int topicId, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'courses/$courseId/discussion_topics/$topicId/view',
      (json) => DiscussionThread.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Future<DiscussionTopic> createTopic(
    int courseId, {
    required String title,
    required String messageHtml,
  }) {
    return _http.send(
      'POST',
      'courses/$courseId/discussion_topics',
      (json) => DiscussionTopic.fromJson(asJsonMap(json)),
      data: {'title': title, 'message': messageHtml},
      invalidates: ['courses/$courseId/discussion_topics'],
    );
  }

  Future<DiscussionEntry> reply(
    int courseId,
    int topicId,
    String messageHtml, {
    int? parentEntryId,
  }) {
    final path = parentEntryId == null
        ? 'courses/$courseId/discussion_topics/$topicId/entries'
        : 'courses/$courseId/discussion_topics/$topicId/entries/$parentEntryId/replies';
    return _http.send(
      'POST',
      path,
      (json) => DiscussionEntry.fromJson(asJsonMap(json)),
      data: {'message': messageHtml},
      invalidates: ['courses/$courseId/discussion_topics'],
    );
  }

  Future<void> markTopicRead(int courseId, int topicId) {
    return _http.send<void>(
      'PUT',
      'courses/$courseId/discussion_topics/$topicId/read_all',
      (_) {},
      invalidates: ['courses/$courseId/discussion_topics'],
    );
  }
}
