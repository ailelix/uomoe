import '../common/errors.dart';
import '../common/paged.dart';
import 'canvas_http.dart';
import 'file_upload.dart';
import 'models/conversation.dart';
import 'models/json_helpers.dart';

class InboxApi {
  InboxApi(this._http, this._uploader);

  final CanvasHttp _http;
  final CanvasFileUploader _uploader;

  Stream<Paged<Conversation>> watchConversations({
    ConversationScope scope = ConversationScope.inbox,
    bool forceNetwork = false,
  }) {
    return _http.watchPage(
      'conversations',
      Conversation.fromJson,
      query: {'scope': scope.name},
      forceNetwork: forceNetwork,
    );
  }

  Stream<Paged<Conversation>> watchNextConversations(
    PageCursor cursor, {
    bool forceNetwork = false,
  }) {
    return _http.watchNextPage(
      cursor,
      Conversation.fromJson,
      forceNetwork: forceNetwork,
    );
  }

  Stream<ConversationDetail> watchConversation(
    int id, {
    bool forceNetwork = false,
  }) {
    return _http.watch(
      'conversations/$id',
      (json) => ConversationDetail.fromJson(asJsonMap(json)),
      forceNetwork: forceNetwork,
    );
  }

  Future<List<int>> _uploadAttachments(List<UploadSource> attachments) async {
    final ids = <int>[];
    for (final src in attachments) {
      final id = await _uploader.upload(
        'users/self/files',
        src,
        extra: const {'parent_folder_path': 'conversation attachments'},
      );
      ids.add(id);
    }
    return ids;
  }

  Future<ConversationDetail> replyConversation(
    int id,
    String body, {
    List<UploadSource> attachments = const [],
  }) async {
    final attachmentIds = await _uploadAttachments(attachments);
    return _http.send(
      'POST',
      'conversations/$id/add_message',
      (json) => ConversationDetail.fromJson(asJsonMap(json)),
      data: {
        'body': body,
        if (attachmentIds.isNotEmpty) 'attachment_ids': attachmentIds,
      },
      invalidates: ['conversations'],
    );
  }

  Future<ConversationDetail> createConversation({
    required List<String> recipientIds,
    required String subject,
    required String body,
    required int courseId,
    List<UploadSource> attachments = const [],
  }) async {
    final attachmentIds = await _uploadAttachments(attachments);
    return _http.send(
      'POST',
      'conversations',
      (json) {
        if (json is List && json.isNotEmpty) {
          return ConversationDetail.fromJson(asJsonMap(json.first));
        }
        return ConversationDetail.fromJson(asJsonMap(json));
      },
      data: {
        'recipients': recipientIds,
        'subject': subject,
        'body': body,
        'context_code': 'course_$courseId',
        'group_conversation': true,
        if (attachmentIds.isNotEmpty) 'attachment_ids': attachmentIds,
      },
      invalidates: ['conversations'],
    );
  }

  Future<List<Recipient>> searchRecipients(int courseId, String query) {
    return _http.getNetworkOnly(
      'search/recipients',
      (json) {
        if (json is! List) {
          throw const ServiceFailureException(
            'Expected JSON array from search/recipients',
          );
        }
        return [for (final item in json) Recipient.fromJson(asJsonMap(item))];
      },
      query: {
        'search': query,
        'context': 'course_$courseId',
        'type': 'user',
      },
    );
  }

  Future<void> markConversationRead(int id) {
    return _http.send<void>(
      'PUT',
      'conversations/$id',
      (_) {},
      data: const {
        'conversation': {'workflow_state': 'read'},
      },
      invalidates: ['conversations'],
    );
  }
}
