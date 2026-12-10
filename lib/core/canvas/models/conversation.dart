import 'file.dart';
import 'json_helpers.dart';

enum ConversationScope { inbox, unread, sent, archived }

class ConversationParticipant {
  const ConversationParticipant({
    required this.id,
    required this.name,
    this.avatarUrl,
  });

  final int id;
  final String name;
  final Uri? avatarUrl;

  factory ConversationParticipant.fromJson(Map<String, Object?> json) {
    return ConversationParticipant(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      avatarUrl: parseUri(json['avatar_url']),
    );
  }
}

class Conversation {
  const Conversation({
    required this.id,
    this.subject = '',
    this.workflowState,
    this.lastMessage,
    this.lastMessageAt,
    this.lastAuthoredMessageAt,
    this.messageCount = 0,
    this.contextName,
    this.participants = const [],
  });

  final int id;
  final String subject;
  final String? workflowState;
  final String? lastMessage;
  final DateTime? lastMessageAt;

  /// When the signed-in user last wrote in this conversation.
  final DateTime? lastAuthoredMessageAt;
  final int messageCount;
  final String? contextName;
  final List<ConversationParticipant> participants;

  bool get isUnread => workflowState == 'unread';

  factory Conversation.fromJson(Map<String, Object?> json) {
    return Conversation(
      id: (json['id'] as num).toInt(),
      subject: (json['subject'] as String?) ?? '',
      workflowState: json['workflow_state'] as String?,
      lastMessage: json['last_message'] as String?,
      lastMessageAt: parseDate(json['last_message_at']),
      lastAuthoredMessageAt: parseDate(json['last_authored_message_at']),
      messageCount: parseInt(json['message_count']) ?? 0,
      contextName: json['context_name'] as String?,
      participants: parseObjectList(
        json['participants'],
        ConversationParticipant.fromJson,
      ),
    );
  }
}

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    this.authorId,
    this.body = '',
    this.createdAt,
    this.attachments = const [],
  });

  final int id;
  final int? authorId;
  final String body;
  final DateTime? createdAt;
  final List<CanvasFile> attachments;

  factory ConversationMessage.fromJson(Map<String, Object?> json) {
    return ConversationMessage(
      id: (json['id'] as num).toInt(),
      authorId: parseInt(json['author_id']),
      body: (json['body'] as String?) ?? '',
      createdAt: parseDate(json['created_at']),
      attachments: parseObjectList(json['attachments'], CanvasFile.fromJson),
    );
  }
}

class ConversationDetail {
  const ConversationDetail({
    required this.id,
    this.subject = '',
    this.workflowState,
    this.contextName,
    this.participants = const [],
    this.messages = const [],
  });

  final int id;
  final String subject;
  final String? workflowState;
  final String? contextName;
  final List<ConversationParticipant> participants;
  final List<ConversationMessage> messages;

  factory ConversationDetail.fromJson(Map<String, Object?> json) {
    return ConversationDetail(
      id: (json['id'] as num).toInt(),
      subject: (json['subject'] as String?) ?? '',
      workflowState: json['workflow_state'] as String?,
      contextName: json['context_name'] as String?,
      participants: parseObjectList(
        json['participants'],
        ConversationParticipant.fromJson,
      ),
      messages: parseObjectList(
        json['messages'],
        ConversationMessage.fromJson,
      ),
    );
  }
}

class Recipient {
  const Recipient({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.commonCourses = const [],
  });

  final String id;
  final String name;
  final Uri? avatarUrl;
  final List<String> commonCourses;

  factory Recipient.fromJson(Map<String, Object?> json) {
    final common = json['common_courses'];
    return Recipient(
      id: '${json['id']}',
      name: (json['name'] as String?) ?? '',
      avatarUrl: parseUri(json['avatar_url']),
      commonCourses: common is Map
          ? [for (final key in common.keys) '$key']
          : const [],
    );
  }
}
