import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/courses/module_sequence_bar.dart';
import 'package:uomoe/features/courses/tabs/module_sequence.dart';
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/discussions/reply_tree.dart';
import 'package:uomoe/features/html/canvas_html.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/html/plain_text_html.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/platform_refresh.dart';

/// Discussion (and linked announcement topic) detail screen at
/// `/courses/:cid/discussions/:tid` (spec §6.5.3, §6.10).
///
/// Renders the topic metadata and [CanvasHtml] body, followed by a flattened
/// reply tree capped at 3 indent levels (with a "Replying to …" banner on
/// deeper replies), a bottom plain-text reply composer (disabled when locked),
/// and marks the topic read on open.
class DiscussionDetailPage extends ConsumerStatefulWidget {
  const DiscussionDetailPage({
    super.key,
    required this.courseId,
    required this.topicId,
    this.moduleItemId,
  });

  final int courseId;
  final int topicId;
  final int? moduleItemId;

  @override
  ConsumerState<DiscussionDetailPage> createState() =>
      _DiscussionDetailPageState();
}

class _DiscussionDetailPageState extends ConsumerState<DiscussionDetailPage> {
  final TextEditingController _composerController = TextEditingController();
  final FocusNode _composerFocusNode = FocusNode();

  CourseTopicKey? _markedReadKey;
  DiscussionEntry? _replyingToEntry;
  String? _replyingToAuthorName;
  bool _submitting = false;
  bool _openingInBrowser = false;
  bool _autoWebRedirectScheduled = false;
  bool _autoWebRedirectFailed = false;

  CourseTopicKey get _key =>
      (courseId: widget.courseId, topicId: widget.topicId);

  @override
  void initState() {
    super.initState();
    _scheduleMarkRead();
  }

  @override
  void didUpdateWidget(covariant DiscussionDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId ||
        oldWidget.topicId != widget.topicId) {
      _replyingToEntry = null;
      _replyingToAuthorName = null;
      _scheduleMarkRead();
    }
  }

  @override
  void dispose() {
    _composerController.dispose();
    _composerFocusNode.dispose();
    super.dispose();
  }

  void _scheduleMarkRead() {
    final key = _key;
    if (_markedReadKey == key) return;
    _markedReadKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(discussionsActionsProvider.notifier)
            .markTopicRead(key.courseId, key.topicId),
      );
    });
  }

  Future<void> _handleRefresh() {
    return ref
        .read(discussionsActionsProvider.notifier)
        .refreshDetail(widget.courseId, widget.topicId);
  }

  Future<void> _refreshTopics() async {
    if (_autoWebRedirectFailed) {
      setState(() {
        _autoWebRedirectFailed = false;
        _autoWebRedirectScheduled = false;
      });
    }
    await ref
        .read(discussionsActionsProvider.notifier)
        .refreshTopics(widget.courseId);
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

  Future<void> _openInBrowser(DiscussionTopic? topic) async {
    if (_openingInBrowser) return;
    setState(() => _openingInBrowser = true);
    try {
      final url = discussionWebUrl(
        courseId: widget.courseId,
        topicId: widget.topicId,
        htmlUrl: topic?.htmlUrl,
      );
      await openLinkTarget(context, ref, CanvasWeb(url));
    } finally {
      if (mounted) {
        setState(() => _openingInBrowser = false);
      }
    }
  }

  void _startReplyToTopic() {
    setState(() {
      _replyingToEntry = null;
      _replyingToAuthorName = null;
    });
    _composerFocusNode.requestFocus();
  }

  void _startReplyToEntry(DiscussionEntry entry, String authorName) {
    setState(() {
      _replyingToEntry = entry;
      _replyingToAuthorName = authorName;
    });
    _composerFocusNode.requestFocus();
  }

  void _clearReplyTarget() {
    setState(() {
      _replyingToEntry = null;
      _replyingToAuthorName = null;
    });
  }

  Future<void> _submitReply() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final rawText = _composerController.text;
    final html = plainTextToHtml(rawText);
    if (html.isEmpty) {
      _showSnackBar(l10n.discussionReplyEmptyError);
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref
          .read(discussionsActionsProvider.notifier)
          .reply(
            courseId: widget.courseId,
            topicId: widget.topicId,
            messageHtml: html,
            parentEntryId: _replyingToEntry?.id,
          );
      if (!mounted) return;
      _composerController.clear();
      _composerFocusNode.unfocus();
      setState(() {
        _replyingToEntry = null;
        _replyingToAuthorName = null;
      });
      _showSnackBar(l10n.discussionReplyPosted);
    } catch (error) {
      if (!mounted) return;
      // Preserve typed text and reply target so the student can retry.
      _showSnackBar(_localizedError(l10n, error));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showSnackBar(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final topicAsync = ref.watch(discussionTopicProvider(_key));
    final threadAsync = ref.watch(discussionThreadProvider(_key));
    final topicUnavailable =
        topicAsync.hasError && discussionNotFound(topicAsync.error);
    final listAsync = topicUnavailable
        ? ref.watch(courseDiscussionsFirstPageProvider(widget.courseId))
        : null;
    final cachedTopic = listAsync?.value?.data.items
        .where((t) => t.id == widget.topicId)
        .firstOrNull;
    final cachedAnonymous =
        cachedTopic != null && isAnonymousDiscussion(cachedTopic);
    final listSettled =
        listAsync == null || listAsync.hasValue || listAsync.hasError;
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final topicSnapshot = topicAsync.hasValue ? topicAsync.requireValue : null;
    final threadSnapshot = threadAsync.asData?.value;
    final loadedTopic = topicSnapshot?.data;

    if (topicUnavailable) {
      if (cachedAnonymous && !_autoWebRedirectFailed) {
        _scheduleAutoWebRedirect(cachedTopic);
        return _buildRedirectingToWeb(l10n, cachedTopic);
      }
      if (!listSettled) {
        return _buildRedirectingToWeb(l10n, cachedTopic);
      }
      return _buildUnavailableTopic(l10n, cachedTopic);
    }

    final appBarTitle =
        loadedTopic != null && loadedTopic.title.trim().isNotEmpty
        ? loadedTopic.title.trim()
        : l10n.routeDiscussionDetail;

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          RefreshButton(onRefresh: _handleRefresh),
          IconButton(
            tooltip: l10n.discussionOpenInCanvas,
            onPressed: _openingInBrowser
                ? null
                : () => unawaited(_openInBrowser(loadedTopic)),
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
      body: AsyncValueView<StreamSnapshot<DiscussionTopic>>(
        value: topicAsync,
        isRefreshing:
            (topicSnapshot?.isRefreshing ?? false) ||
            (threadSnapshot?.isRefreshing ?? false),
        cachedAt: topicSnapshot?.updatedAt,
        onRetry: _handleRefresh,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (topicFeed) {
          final topic = topicFeed.data;
          final thread = threadSnapshot?.data;
          final replyRows = thread != null
              ? flattenReplies(
                  thread.entries,
                  participants: thread.participants,
                )
              : const <ReplyRow>[];

          return Column(
            children: [
              Expanded(
                child: PlatformRefresh(
                  onRefresh: _handleRefresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      _TopicHeaderSection(
                        courseId: widget.courseId,
                        topic: topic,
                        locale: locale,
                        onReplyToTopic: topic.locked
                            ? null
                            : _startReplyToTopic,
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Text(
                          thread != null
                              ? '${l10n.discussionRepliesHeader} (${replyRows.length})'
                              : l10n.discussionRepliesHeader,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (threadAsync.hasValue)
                        if (replyRows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 20,
                            ),
                            child: Text(
                              l10n.discussionRepliesEmpty,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          for (var i = 0; i < replyRows.length; i++) ...[
                            _ReplyRowTile(
                              courseId: widget.courseId,
                              row: replyRows[i],
                              participants: thread!.participants,
                              locale: locale,
                              canReply: !topic.locked,
                              onReply: (entry, authorName) =>
                                  _startReplyToEntry(entry, authorName),
                            ),
                            if (i < replyRows.length - 1)
                              const Divider(height: 1, indent: 16),
                          ]
                      else if (threadAsync.hasError)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: discussionNotFound(threadAsync.error)
                              ? _DiscussionUnavailableNotice(
                                  message: l10n.discussionAnonymousNotice,
                                  onOpen: _openingInBrowser
                                      ? null
                                      : () => unawaited(
                                          _openInBrowser(loadedTopic),
                                        ),
                                )
                              : Column(
                                  children: [
                                    Text(
                                      _localizedError(l10n, threadAsync.error!),
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: colorScheme.error),
                                    ),
                                    const SizedBox(height: 8),
                                    FilledButton.tonalIcon(
                                      onPressed: () => unawaited(
                                        ref
                                            .read(
                                              discussionsActionsProvider
                                                  .notifier,
                                            )
                                            .refreshThread(
                                              widget.courseId,
                                              widget.topicId,
                                            ),
                                      ),
                                      icon: const Icon(Icons.refresh),
                                      label: Text(l10n.retry),
                                    ),
                                  ],
                                ),
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      ModuleSequenceBar(
                        courseId: widget.courseId,
                        moduleItemId: widget.moduleItemId,
                        asset: ModuleAsset(
                          type: 'discussion',
                          contentId: widget.topicId,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _BottomReplyArea(
                locked: topic.locked,
                replyingToAuthorName: _replyingToEntry != null
                    ? (_replyingToAuthorName ?? l10n.discussionUnknownAuthor)
                    : null,
                controller: _composerController,
                focusNode: _composerFocusNode,
                submitting: _submitting,
                onClearReplyTarget: _clearReplyTarget,
                onSubmit: _submitReply,
              ),
            ],
          );
        },
      ),
    );
  }

  void _scheduleAutoWebRedirect(DiscussionTopic topic) {
    if (_autoWebRedirectScheduled) return;
    _autoWebRedirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final url = discussionWebUrl(
        courseId: widget.courseId,
        topicId: widget.topicId,
        htmlUrl: topic.htmlUrl,
      );
      try {
        final authenticated = await ref
            .read(canvasClientProvider)
            .webSession
            .authenticatedUrl(url);
        if (!mounted) return;
        // Replace the detail page so Back returns to the list/caller instead
        // of the intermediary page.
        context.replace('/web', extra: authenticated);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _autoWebRedirectFailed = true;
          _autoWebRedirectScheduled = false;
        });
      }
    });
  }

  Widget _buildRedirectingToWeb(AppLocalizations l10n, DiscussionTopic? topic) {
    final title = topic != null && topic.title.trim().isNotEmpty
        ? topic.title.trim()
        : l10n.routeDiscussionDetail;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildUnavailableTopic(AppLocalizations l10n, DiscussionTopic? topic) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final title = topic != null && topic.title.trim().isNotEmpty
        ? topic.title.trim()
        : l10n.routeDiscussionDetail;
    final anonymous = topic != null && isAnonymousDiscussion(topic);
    final message = anonymous
        ? l10n.discussionAnonymousNotice
        : l10n.discussionUnavailableBody;

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          RefreshButton(onRefresh: _refreshTopics),
          IconButton(
            tooltip: l10n.discussionOpenInCanvas,
            onPressed: _openingInBrowser
                ? null
                : () => unawaited(_openInBrowser(topic)),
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
      body: PlatformRefresh(
        onRefresh: _refreshTopics,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (topic != null)
              _TopicHeaderSection(
                courseId: widget.courseId,
                topic: topic,
                locale: locale,
                onReplyToTopic: null,
              ),
            if (topic != null) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: _DiscussionUnavailableNotice(
                message: message,
                onOpen: _openingInBrowser
                    ? null
                    : () => unawaited(_openInBrowser(topic)),
              ),
            ),
            const SizedBox(height: 8),
            ModuleSequenceBar(
              courseId: widget.courseId,
              moduleItemId: widget.moduleItemId,
              asset: ModuleAsset(type: 'discussion', contentId: widget.topicId),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicHeaderSection extends StatelessWidget {
  const _TopicHeaderSection({
    required this.courseId,
    required this.topic,
    required this.locale,
    required this.onReplyToTopic,
  });

  final int courseId;
  final DiscussionTopic topic;
  final String locale;
  final VoidCallback? onReplyToTopic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final author = topic.authorName?.trim();
    final postedAt = topic.postedAt;
    final metaParts = <String>[
      if (author != null && author.isNotEmpty) author,
      if (postedAt != null)
        DateFormat.yMMMd(locale).add_Hm().format(postedAt.toLocal()),
    ];
    final body = topic.messageHtml?.trim();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (topic.pinned || topic.locked) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (topic.pinned)
                  _TopicBadge(
                    icon: Icons.push_pin_outlined,
                    label: l10n.discussionPinned,
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                  ),
                if (topic.locked)
                  _TopicBadge(
                    icon: Icons.lock_outline,
                    label: l10n.discussionLocked,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(topic.title, style: theme.textTheme.headlineSmall),
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              metaParts.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (body == null || body.isEmpty)
            Text(
              l10n.discussionEmptyBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            CanvasHtml(html: topic.messageHtml!, courseId: courseId),
          if (onReplyToTopic != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onReplyToTopic,
                icon: const Icon(Icons.reply, size: 18),
                label: Text(l10n.discussionReplyToTopicAction),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DiscussionUnavailableNotice extends StatelessWidget {
  const _DiscussionUnavailableNotice({
    required this.message,
    required this.onOpen,
  });

  final String message;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          message,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: onOpen,
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.discussionOpenInCanvas),
          ),
        ),
      ],
    );
  }
}

class _TopicBadge extends StatelessWidget {
  const _TopicBadge({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyRowTile extends StatelessWidget {
  const _ReplyRowTile({
    required this.courseId,
    required this.row,
    required this.participants,
    required this.locale,
    required this.canReply,
    required this.onReply,
  });

  final int courseId;
  final ReplyRow row;
  final Map<int, DiscussionParticipant> participants;
  final String locale;
  final bool canReply;
  final void Function(DiscussionEntry entry, String authorName) onReply;

  static const double _indentUnitPx = 16.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entry = row.entry;
    final leftIndent = row.indent * _indentUnitPx;

    Widget content;
    if (entry.deleted) {
      content = Text(
        l10n.discussionDeletedReply,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    } else {
      final authorName =
          resolveEntryAuthorName(entry, participants) ??
          l10n.discussionUnknownAuthor;
      final createdAt = entry.createdAt;
      final timestamp = createdAt != null
          ? DateFormat.yMMMd(locale).add_Hm().format(createdAt.toLocal())
          : null;
      final body = entry.messageHtml?.trim();

      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (row.replyingToName != null) ...[
            Row(
              children: [
                Icon(
                  Icons.reply,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    l10n.discussionReplyingTo(row.replyingToName!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (timestamp != null) ...[
                const SizedBox(width: 8),
                Text(
                  timestamp,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          if (body != null && body.isNotEmpty) ...[
            const SizedBox(height: 6),
            CanvasHtml(html: entry.messageHtml!, courseId: courseId),
          ],
          if (canReply) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => onReply(entry, authorName),
                icon: const Icon(Icons.reply, size: 16),
                label: Text(l10n.discussionReplyAction),
              ),
            ),
          ],
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16 + leftIndent, 12, 16, 12),
      child: row.indent > 0
          ? Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: colorScheme.outlineVariant, width: 2),
                ),
              ),
              padding: const EdgeInsets.only(left: 12),
              child: content,
            )
          : content,
    );
  }
}

class _BottomReplyArea extends StatelessWidget {
  const _BottomReplyArea({
    required this.locked,
    required this.replyingToAuthorName,
    required this.controller,
    required this.focusNode,
    required this.submitting,
    required this.onClearReplyTarget,
    required this.onSubmit,
  });

  final bool locked;
  final String? replyingToAuthorName;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool submitting;
  final VoidCallback onClearReplyTarget;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: locked
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.discussionLockedBanner,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (replyingToAuthorName != null) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.reply,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.discussionReplyingTo(
                                    replyingToAuthorName!,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: l10n.cancel,
                                onPressed: submitting
                                    ? null
                                    : onClearReplyTarget,
                                icon: const Icon(Icons.close, size: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: controller,
                                focusNode: focusNode,
                                enabled: !submitting,
                                minLines: 1,
                                maxLines: 5,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                decoration: InputDecoration(
                                  hintText: l10n.discussionReplyHint,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: controller,
                              builder: (context, value, _) {
                                final canSend =
                                    !submitting && value.text.trim().isNotEmpty;
                                return IconButton.filled(
                                  tooltip: l10n.discussionReplySend,
                                  onPressed: canSend
                                      ? () => unawaited(onSubmit())
                                      : null,
                                  icon: submitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.send),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Whether [error] is a Canvas 404 for the topic or its `/view` endpoint.
@visibleForTesting
bool discussionNotFound(Object? error) =>
    error is ServerRejectedException && error.statusCode == 404;

String _localizedError(AppLocalizations l10n, Object error) {
  return switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) => l10n.errorServerRejected(
      statusCode,
    ),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorUnknown,
  };
}
