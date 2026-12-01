import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_status.dart'
    show mimeTypeForFileName;
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/files/files_helpers.dart';
import 'package:uomoe/features/messages/messages_logic.dart';
import 'package:uomoe/features/messages/messages_page.dart';
import 'package:uomoe/features/messages/messages_providers.dart';

class _ComposeAttachment {
  _ComposeAttachment({
    required this.file,
    required this.sizeBytes,
  });

  final PlatformFile file;
  int? sizeBytes;
}

/// Compose a new Canvas Inbox message at `/messages/compose` (spec §6.6).
///
/// Flow: course picker (visible courses) → debounced recipient search with
/// multi-select chips → subject → body → attachments → send.
class ComposePage extends ConsumerStatefulWidget {
  const ComposePage({super.key});

  @override
  ConsumerState<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends ConsumerState<ComposePage> {
  final TextEditingController _recipientQueryController =
      TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  final List<Recipient> _selectedRecipients = [];
  final List<_ComposeAttachment> _attachments = [];

  int? _selectedCourseId;
  Timer? _searchDebounce;
  int _searchGeneration = 0;
  bool _searchingRecipients = false;
  List<Recipient> _searchResults = const [];
  String? _searchError;

  bool _pickingFiles = false;
  bool _sending = false;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _bodyController.addListener(_onFormChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _bodyController.removeListener(_onFormChanged);
    _recipientQueryController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _onFormChanged() {
    setState(() {
      if (_sendError != null) {
        _sendError = null;
      }
    });
  }

  void _navigateClose(BuildContext context) {
    if (MessagesPaneScope.isTwoPaneOf(context)) {
      context.go('/messages');
      return;
    }
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/messages');
    }
  }

  void _onCourseSelected(int? courseId) {
    if (courseId == null || courseId == _selectedCourseId) return;
    _searchDebounce?.cancel();
    _searchGeneration++;
    setState(() {
      _selectedCourseId = courseId;
      _searchResults = const [];
      _searchError = null;
      _searchingRecipients = false;
      _sendError = null;
    });
    final query = _recipientQueryController.text.trim();
    if (query.isNotEmpty) {
      _scheduleRecipientSearch(query);
    }
  }

  void _onRecipientQueryChanged(String raw) {
    final query = raw.trim();
    _searchDebounce?.cancel();
    if (_selectedCourseId == null || query.isEmpty) {
      _searchGeneration++;
      setState(() {
        _searchingRecipients = false;
        _searchResults = const [];
        _searchError = null;
      });
      return;
    }
    _scheduleRecipientSearch(query);
  }

  void _scheduleRecipientSearch(String query) {
    _searchDebounce?.cancel();
    final courseId = _selectedCourseId;
    if (courseId == null) return;

    final generation = ++_searchGeneration;
    setState(() {
      _searchingRecipients = true;
      _searchError = null;
    });

    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final rawResults = await ref
            .read(canvasClientProvider)
            .inbox
            .searchRecipients(courseId, query);
        if (!mounted || generation != _searchGeneration) return;
        final excludeIds = {for (final r in _selectedRecipients) r.id};
        setState(() {
          _searchingRecipients = false;
          _searchResults = deduplicateRecipients(
            rawResults,
            excludeIds: excludeIds,
          );
          _searchError = null;
        });
      } catch (error) {
        if (!mounted || generation != _searchGeneration) return;
        final l10n = AppLocalizations.of(context)!;
        setState(() {
          _searchingRecipients = false;
          _searchResults = const [];
          _searchError = localizedMessageError(l10n, error);
        });
      }
    });
  }

  void _addRecipient(Recipient recipient) {
    if (_sending) return;
    final alreadySelected = _selectedRecipients.any(
      (r) => r.id == recipient.id,
    );
    if (alreadySelected) return;
    setState(() {
      _selectedRecipients.add(recipient);
      _searchResults = [
        for (final r in _searchResults)
          if (r.id != recipient.id) r,
      ];
      _sendError = null;
    });
  }

  void _removeRecipient(Recipient recipient) {
    if (_sending) return;
    setState(() {
      _selectedRecipients.removeWhere((r) => r.id == recipient.id);
      _sendError = null;
    });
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
      final added = <_ComposeAttachment>[];
      for (final file in files) {
        if (!existingUris.add(file.uri)) continue;
        final size = file.lengthSync() ?? await file.length();
        added.add(_ComposeAttachment(file: file, sizeBytes: size));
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

  Future<void> _send() async {
    final courseId = _selectedCourseId;
    if (_sending ||
        courseId == null ||
        !canSendNewMessage(
          recipients: _selectedRecipients,
          body: _bodyController.text,
        )) {
      return;
    }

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
          throw const _ComposeFileReadFailure();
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

      final created = await ref
          .read(messagesActionsProvider.notifier)
          .createConversation(
            recipientIds: [for (final r in _selectedRecipients) r.id],
            subject: _subjectController.text.trim(),
            body: _bodyController.text.trim(),
            courseId: courseId,
            attachments: sources,
          );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.messagesComposeSent)));

      final targetLocation = '/messages/conversations/${created.id}';
      if (MessagesPaneScope.isTwoPaneOf(context)) {
        context.go(targetLocation);
      } else if (GoRouter.of(context).canPop()) {
        context.pushReplacement(targetLocation);
      } else {
        context.go(targetLocation);
      }
    } on _ComposeFileReadFailure {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sendError = l10n.messagesFileReadError;
      });
    } catch (error) {
      if (!mounted) return;
      // Preserve all user input on error.
      setState(() {
        _sending = false;
        _sendError = localizedMessageError(l10n, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isTwoPane = MessagesPaneScope.isTwoPaneOf(context);
    final coursesAsync = ref.watch(messagesVisibleCoursesProvider);

    final courses = coursesAsync.asData?.value ?? const <Course>[];
    if (_selectedCourseId != null &&
        courses.isNotEmpty &&
        !courses.any((c) => c.id == _selectedCourseId)) {
      _selectedCourseId = null;
    } else if (_selectedCourseId == null && courses.length == 1) {
      _selectedCourseId = courses.first.id;
    }

    final canSend =
        !_sending &&
        _selectedCourseId != null &&
        canSendNewMessage(
          recipients: _selectedRecipients,
          body: _bodyController.text,
        );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isTwoPane
            ? null
            : BackButton(onPressed: () => _navigateClose(context)),
        title: Text(l10n.routeComposeMessage),
        actions: [
          if (isTwoPane)
            IconButton(
              tooltip: l10n.close,
              onPressed: () => _navigateClose(context),
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCoursePicker(context, l10n, coursesAsync),
                  const SizedBox(height: 16),
                  _buildRecipientSection(context, l10n),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _subjectController,
                    enabled: !_sending,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.messagesComposeSubjectLabel,
                      hintText: l10n.messagesComposeSubjectHint,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _bodyController,
                    enabled: !_sending,
                    minLines: 5,
                    maxLines: 12,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      labelText: l10n.messagesComposeBodyLabel,
                      hintText: l10n.messagesComposeBodyHint,
                      alignLabelWithHint: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildAttachmentsSection(context, l10n),
                  if (_sendError != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 20,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _sendError!,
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
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                top: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: canSend ? () => unawaited(_send()) : null,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    label: Text(
                      _sending
                          ? l10n.messagesComposeSending
                          : l10n.messagesComposeSend,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoursePicker(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<List<Course>> coursesAsync,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (coursesAsync.hasError && !coursesAsync.hasValue) {
      return Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  localizedMessageError(l10n, coursesAsync.error!),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: () =>
                    unawaited(ref.read(coursesActionsProvider.notifier).refresh()),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (!coursesAsync.hasValue) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.messagesComposeCourseLabel,
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
      );
    }

    final courses = coursesAsync.requireValue;
    if (courses.isEmpty) {
      return Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            l10n.messagesComposeNoCourses,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return DropdownButtonFormField<int>(
      key: ValueKey(_selectedCourseId),
      initialValue: _selectedCourseId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: l10n.messagesComposeCourseLabel,
        hintText: l10n.messagesComposeCourseHint,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final course in courses)
          DropdownMenuItem<int>(
            value: course.id,
            child: Text(
              _courseDropdownLabel(course),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _sending ? null : _onCourseSelected,
    );
  }

  Widget _buildRecipientSection(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final query = _recipientQueryController.text.trim();
    final hasCourse = _selectedCourseId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.messagesComposeRecipientsLabel,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (_selectedRecipients.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final recipient in _selectedRecipients)
                InputChip(
                  avatar: const Icon(Icons.person_outline, size: 18),
                  label: Text(
                    recipient.name.trim().isNotEmpty
                        ? recipient.name.trim()
                        : recipient.id,
                  ),
                  onDeleted: _sending
                      ? null
                      : () => _removeRecipient(recipient),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _recipientQueryController,
          enabled: hasCourse && !_sending,
          onChanged: _onRecipientQueryChanged,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchingRecipients
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: _sending
                        ? null
                        : () {
                            _recipientQueryController.clear();
                            _onRecipientQueryChanged('');
                          },
                  )
                : null,
            hintText: hasCourse
                ? l10n.messagesComposeRecipientSearchHint
                : l10n.messagesComposeSelectCourseFirst,
            border: const OutlineInputBorder(),
          ),
        ),
        if (_searchError != null) ...[
          const SizedBox(height: 8),
          Text(
            _searchError!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ] else if (hasCourse &&
            query.isNotEmpty &&
            !_searchingRecipients &&
            _searchResults.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.messagesComposeNoRecipientsFound,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ] else if (_searchResults.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card.outlined(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final recipient = _searchResults[index];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_add_outlined),
                    title: Text(
                      recipient.name.trim().isNotEmpty
                          ? recipient.name.trim()
                          : recipient.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _addRecipient(recipient),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAttachmentsSection(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: (_sending || _pickingFiles)
                ? null
                : () => unawaited(_pickAttachments()),
            icon: const Icon(Icons.attach_file),
            label: Text(l10n.messagesAttachFiles),
          ),
        ),
        if (_attachments.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _attachments.length; i++)
                InputChip(
                  avatar: const Icon(Icons.insert_drive_file_outlined, size: 16),
                  label: Text(
                    _attachments[i].sizeBytes != null
                        ? '${_attachments[i].file.name} (${formatFileSize(_attachments[i].sizeBytes!)})'
                        : _attachments[i].file.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onDeleted: _sending ? null : () => _removeAttachment(i),
                  deleteButtonTooltipMessage: l10n.messagesRemoveAttachment,
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _courseDropdownLabel(Course course) {
    final code = course.courseCode?.trim();
    final name = course.name.trim();
    if (code != null && code.isNotEmpty && name.isNotEmpty && code != name) {
      return '$code · $name';
    }
    return name.isNotEmpty ? name : (code ?? '#${course.id}');
  }
}

class _ComposeFileReadFailure implements Exception {
  const _ComposeFileReadFailure();
}
