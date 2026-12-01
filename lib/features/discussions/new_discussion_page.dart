import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_providers.dart';
import 'package:uomoe/features/html/plain_text_html.dart';

/// Simple plain-text composer page for creating a new discussion topic at
/// `/courses/:cid/discussions/new` (spec §6.5.3).
class NewDiscussionPage extends ConsumerStatefulWidget {
  const NewDiscussionPage({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<NewDiscussionPage> createState() => _NewDiscussionPageState();
}

class _NewDiscussionPageState extends ConsumerState<NewDiscussionPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool _submitting = false;
  bool _showTitleError = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _showTitleError = true;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _showTitleError = false;
      _errorMessage = null;
    });

    try {
      final html = plainTextToHtml(_bodyController.text);
      await ref
          .read(discussionsActionsProvider.notifier)
          .createTopic(
            courseId: widget.courseId,
            title: title,
            messageHtml: html,
          );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.discussionCreated)));
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      // Preserve typed title and body so the student can retry.
      setState(() {
        _errorMessage = _localizedError(l10n, error);
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.discussionNewAction)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_showTitleError) {
                  setState(() => _showTitleError = false);
                }
              },
              decoration: InputDecoration(
                labelText: l10n.discussionNewTitleLabel,
                hintText: l10n.discussionNewTitleHint,
                errorText: _showTitleError
                    ? l10n.discussionNewTitleRequired
                    : null,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bodyController,
              enabled: !_submitting,
              minLines: 6,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                labelText: l10n.discussionNewBodyLabel,
                hintText: l10n.discussionNewBodyHint,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                color: colorScheme.errorContainer,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _submitting ? null : () => unawaited(_submit()),
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(
                _submitting ? l10n.discussionPosting : l10n.discussionPostAction,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _localizedError(AppLocalizations l10n, Object error) {
  return switch (error) {
    NeedsLoginException() => l10n.errorNeedsLogin,
    OfflineException() => l10n.errorOffline,
    ServerRejectedException(:final statusCode) =>
      l10n.errorServerRejected(statusCode),
    ServiceFailureException() => l10n.errorServiceFailure,
    _ => l10n.errorUnknown,
  };
}
