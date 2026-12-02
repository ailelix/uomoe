import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_status.dart'
    show mimeTypeForFileName;
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/files/folder_page.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/messages/messages_logic.dart';
import 'package:uomoe/features/messages/messages_page.dart';
import 'package:uomoe/features/messages/messages_providers.dart';
import 'package:uomoe/features/video/video_routes.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';

class _PickedAttachment {
  _PickedAttachment({
    required this.file,
    required this.sizeBytes,
  });

  final PlatformFile file;
  int? sizeBytes;
}

/// Conversation thread screen at `/messages/conversations/:id` (spec §6.6).
///
/// Displays email-style messages ordered oldest→newest with author, timestamp,
/// body, and tappable attachments, plus a bottom reply bar supporting file
/// attachments. Marks the conversation read on open (non-fatal offline).
class ConversationPage extends ConsumerStatefulWidget {
  const ConversationPage({
    super.key,
    required this.conversationId,
  });

  final int conversationId;

  @override
  ConsumerState<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends ConsumerState<ConversationPage> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_PickedAttachment> _attachments = [];

  int? _markedReadId;
  bool _pickingFiles = false;
  bool _sending = false;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _replyController.addListener(_onReplyChanged);
    _scheduleMarkRead();
  }

  @override
  void didUpdateWidget(covariant ConversationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversationId != widget.conversationId) {
      _replyController.clear();
      _attachments.clear();
      _sendError = null;
      _sending = false;
      _scheduleMarkRead();
    }
  }

  @override
  void dispose() {
    _replyController.removeListener(_onReplyChanged);
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onReplyChanged() {
    setState(() {
      if (_sendError != null) {
        _sendError = null;
      }
    });
  }

  void _scheduleMarkRead() {
    final id = widget.conversationId;
    if (id <= 0 || _markedReadId == id) return;
    _markedReadId = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(messagesActionsProvider.notifier).markConversationRead(id),
      );
    });
  }

  void _navigateBack(BuildContext context) {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/messages');
    }
  }

  Future<void> _handleRefresh() {
    return ref
        .read(messagesActionsProvider.notifier)
        .refreshConversation(widget.conversationId);
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await _handleRefresh();
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  Future<void> _pickAttachments() async {
    if (_sending || _pickingFiles) return;
    setState(() {
      _pickingFiles = true;
      _sendError = null;
    });

    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (!mounted || files.isEmpty) return;

      final existingUris = {for (final item in _attachments) item.file.uri};
      final added = <_PickedAttachment>[];
      for (final file in files) {
        if (!existingUris.add(file.uri)) continue;
        final size = file.lengthSync() ?? await file.length();
        added.add(_PickedAttachment(file: file, sizeBytes: size));
      }

      if (!mounted) return;
      setState(() {
        _attachments.addAll(added);
      });
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _sendError = localizedMessageError(l10n, error);
      });
    } finally {
      if (mounted) {
        setState(() => _pickingFiles = false);
      }
    }
  }

  void _removeAttachment(int index) {
    if (_sending) return;
    setState(() {
      _attachments.removeAt(index);
      _sendError = null;
    });
  }

  Future<void> _sendReply() async {
    final body = _replyController.text.trim();
    if (_sending || body.isEmpty) return;

    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _sending = true;
      _sendError = null;
    });

    try {
      final sources = <UploadSource>[];
      for (final picked in _attachments) {
        final length = picked.sizeBytes ?? await picked.file.length();
        if (length == null) {
          throw const _AttachmentReadFailure();
        }
        picked.sizeBytes = length;
        sources.add(
          UploadSource(
            fileName: picked.file.name,
            length: length,
            contentType: mimeTypeForFileName(picked.file.name),
            open: picked.file.readAsByteStream,
          ),
        );
      }

      await ref
          .read(messagesActionsProvider.notifier)
          .replyConversation(
            conversationId: widget.conversationId,
            body: body,
            attachments: sources,
          );

      if (!mounted) return;
      setState(() {
        _sending = false;
        _sendError = null;
        _replyController.clear();
        _attachments.clear();
      });

      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.messagesReplySent)));

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        unawaited(
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          ),
        );
      });
    } on _AttachmentReadFailure {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sendError = l10n.messagesFileReadError;
      });
    } catch (error) {
      if (!mounted) return;
      // Preserve typed text and picked attachments on failure.
      setState(() {
        _sending = false;
        _sendError = localizedMessageError(l10n, error);
      });
    }
  }

  void _openAttachment(CanvasFile attachment) {
    if (attachment.id > 0) {
      unawaited(context.push('/files/${attachment.id}', extra: attachment));
      return;
    }
    final url = attachment.url;
    if (url != null) {
      unawaited(
        openLinkTarget(
          context,
          ref,
          linkTargetFor(url, videoBranchRoot: videoBranchRootOf(context)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isTwoPane = MessagesPaneScope.isTwoPaneOf(context);

    final detailAsync = ref.watch(
      conversationDetailProvider(widget.conversationId),
    );
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = detailAsync.hasValue ? detailAsync.requireValue : null;
    final detail = snapshot?.data;
    final title = detail == null
        ? l10n.routeConversation
        : detail.subject.trim().isNotEmpty
        ? detail.subject.trim()
        : l10n.messagesNoSubject;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isTwoPane
            ? null
            : BackButton(onPressed: () => _navigateBack(context)),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: AsyncValueView<StreamSnapshot<ConversationDetail>>(
        value: detailAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: _handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final conv = feed.data;
          final messages = sortConversationMessagesOldestFirst(conv.messages);
          final participantNames = [
            for (final p in conv.participants)
              if (p.name.trim().isNotEmpty) p.name.trim(),
          ];
          final contextName = conv.contextName?.trim();

          return Column(
            children: [
              if ((contextName != null && contextName.isNotEmpty) ||
                  participantNames.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    border: Border(
                      bottom: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (contextName != null && contextName.isNotEmpty)
                        Text(
                          contextName,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (participantNames.isNotEmpty) ...[
                        if (contextName != null && contextName.isNotEmpty)
                          const SizedBox(height: 2),
                        Text(
                          participantNames.join(', '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _handleRefresh,
                  child: messages.isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: EmptyState(
                                    icon: Icons.mail_outline,
                                    message: l10n.messagesConversationEmpty,
                                  ),
                                ),
                              ),
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: messages.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final author =
                                resolveMessageAuthorName(
                                  msg,
                                  conv.participants,
                                ) ??
                                l10n.messagesUnknownAuthor;
                            return _ConversationMessageCard(
                              message: msg,
                              authorName: author,
                              locale: locale,
                              onTapAttachment: _openAttachment,
                            );
                          },
                        ),
                ),
              ),
              _buildReplyBar(context, l10n),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReplyBar(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canSend = !_sending && _replyController.text.trim().isNotEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_sendError != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _sendError!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (_attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _attachments.length; i++)
                      InputChip(
                        avatar: const Icon(Icons.attach_file, size: 16),
                        label: Text(
                          _attachments[i].sizeBytes != null
                              ? '${_attachments[i].file.name} (${formatFileSize(_attachments[i].sizeBytes!)})'
                              : _attachments[i].file.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onDeleted: _sending
                            ? null
                            : () => _removeAttachment(i),
                        deleteButtonTooltipMessage:
                            l10n.messagesRemoveAttachment,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: l10n.messagesAttachFiles,
                    onPressed: (_sending || _pickingFiles)
                        ? null
                        : () => unawaited(_pickAttachments()),
                    icon: const Icon(Icons.attach_file),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.multiline,
                      decoration: InputDecoration(
                        hintText: l10n.messagesReplyHint,
                        isDense: true,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: canSend ? () => unawaited(_sendReply()) : null,
                    child: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.messagesReplySend),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationMessageCard extends StatelessWidget {
  const _ConversationMessageCard({
    required this.message,
    required this.authorName,
    required this.locale,
    required this.onTapAttachment,
  });

  final ConversationMessage message;
  final String authorName;
  final String locale;
  final ValueChanged<CanvasFile> onTapAttachment;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final createdAt = message.createdAt;
    final dateText = createdAt != null
        ? DateFormat.yMMMd(locale).add_Hm().format(createdAt.toLocal())
        : null;

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    authorName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (dateText != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    dateText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(
              message.body.trim(),
              style: theme.textTheme.bodyMedium,
            ),
            if (message.attachments.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Text(
                l10n.messagesAttachmentsLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final attachment in message.attachments)
                    _AttachmentChip(
                      attachment: attachment,
                      onTap: () => onTapAttachment(attachment),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.attachment,
    required this.onTap,
  });

  final CanvasFile attachment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf(
      attachment.contentType ?? '',
      attachment.displayName,
    );
    final label = attachment.size > 0
        ? '${attachment.displayName} (${formatFileSize(attachment.size)})'
        : attachment.displayName;

    return ActionChip(
      avatar: Icon(iconForFileKind(kind), size: 18),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: onTap,
    );
  }
}

class _AttachmentReadFailure implements Exception {
  const _AttachmentReadFailure();
}
