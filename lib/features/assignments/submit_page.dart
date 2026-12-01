import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/assignments/assignment_providers.dart';
import 'package:uomoe/features/assignments/assignment_status.dart';
import 'package:uomoe/features/assignments/assignment_widgets.dart';
import 'package:uomoe/features/courses/course_providers.dart';
import 'package:uomoe/features/html/plain_text_html.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/segmented_toggle.dart';
import 'package:uomoe/shared/state_views.dart';

enum _FileUploadStage { idle, waiting, uploading, uploaded }

class _PickedUploadFile {
  _PickedUploadFile({
    required this.file,
    required this.sizeBytes,
  });

  final PlatformFile file;
  int? sizeBytes;
  _FileUploadStage stage = _FileUploadStage.idle;
}

/// Assignment submission screen at `/courses/:cid/assignments/:aid/submit`
/// (spec §6.5.2).
///
/// Supports multi-file upload via `file_picker` (with indeterminate per-file
/// upload progress), plain text entry converted with [plainTextToHtml], and
/// validated `http`/`https` URL submission.
class SubmitPage extends ConsumerStatefulWidget {
  const SubmitPage({
    super.key,
    required this.courseId,
    required this.assignmentId,
  });

  final int courseId;
  final int assignmentId;

  @override
  ConsumerState<SubmitPage> createState() => _SubmitPageState();
}

class _SubmitPageState extends ConsumerState<SubmitPage> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  final List<_PickedUploadFile> _pickedFiles = [];
  SubmitAction? _selectedAction;
  bool _submitting = false;
  bool _pickingFiles = false;
  String? _validationError;
  String? _submitError;

  CourseAssignmentKey get _key => (
    courseId: widget.courseId,
    assignmentId: widget.assignmentId,
  );

  @override
  void dispose() {
    _textController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _handleSignInAgain() async {
    try {
      await ref.read(canvasAuthProvider).login();
      if (!mounted) return;
      await ref
          .read(assignmentsActionsProvider.notifier)
          .refreshDetail(widget.courseId, widget.assignmentId);
    } catch (_) {
      // Session state remains needsInteractiveLogin so the banner stays visible.
    }
  }

  List<String> _normalizedExtensions(Assignment assignment) {
    return [
      for (final raw in assignment.allowedExtensions)
        if (raw.trim().replaceFirst(RegExp(r'^\.+'), '').isNotEmpty)
          raw.trim().replaceFirst(RegExp(r'^\.+'), '').toLowerCase(),
    ];
  }

  Future<void> _pickFiles(Assignment assignment) async {
    if (_submitting || _pickingFiles) return;
    setState(() {
      _pickingFiles = true;
      _validationError = null;
      _submitError = null;
    });

    try {
      final extensions = _normalizedExtensions(assignment);
      final files = await FilePicker.pickFiles(
        type: extensions.isNotEmpty ? FileType.custom : FileType.any,
        allowedExtensions: extensions.isNotEmpty ? extensions : null,
      );
      if (!mounted || files.isEmpty) return;

      final existingUris = {for (final item in _pickedFiles) item.file.uri};
      final added = <_PickedUploadFile>[];
      for (final file in files) {
        if (!existingUris.add(file.uri)) continue;
        final size = file.lengthSync() ?? await file.length();
        added.add(_PickedUploadFile(file: file, sizeBytes: size));
      }

      if (!mounted) return;
      setState(() {
        _pickedFiles.addAll(added);
      });
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _submitError = localizedAssignmentError(l10n, error);
      });
    } finally {
      if (mounted) {
        setState(() => _pickingFiles = false);
      }
    }
  }

  void _removeFile(int index) {
    if (_submitting) return;
    setState(() {
      _pickedFiles.removeAt(index);
      _validationError = null;
      _submitError = null;
    });
  }

  Future<void> _submitFiles() async {
    final l10n = AppLocalizations.of(context)!;
    if (_pickedFiles.isEmpty) {
      setState(() => _validationError = l10n.submitNoFilesSelected);
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
      _submitError = null;
      for (final item in _pickedFiles) {
        item.stage = _FileUploadStage.waiting;
      }
    });

    try {
      final sources = <UploadSource>[];
      for (var i = 0; i < _pickedFiles.length; i++) {
        final picked = _pickedFiles[i];
        final length = picked.sizeBytes ?? await picked.file.length();
        if (length == null) {
          throw const _FileReadFailure();
        }
        picked.sizeBytes = length;

        final fileIndex = i;
        sources.add(
          UploadSource(
            fileName: picked.file.name,
            length: length,
            contentType: mimeTypeForFileName(picked.file.name),
            open: () {
              if (mounted) {
                setState(() {
                  for (var j = 0; j < _pickedFiles.length; j++) {
                    if (j < fileIndex) {
                      _pickedFiles[j].stage = _FileUploadStage.uploaded;
                    } else if (j == fileIndex) {
                      _pickedFiles[j].stage = _FileUploadStage.uploading;
                    }
                  }
                });
              }
              return picked.file.readAsByteStream();
            },
          ),
        );
      }

      await ref
          .read(assignmentsActionsProvider.notifier)
          .submitFiles(widget.courseId, widget.assignmentId, sources);

      if (!mounted) return;
      _onSubmitSuccess();
    } on _FileReadFailure {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _resetUploadStages();
        _submitError = l10n.submitFileReadError;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _resetUploadStages();
        _submitError = localizedAssignmentError(l10n, error);
      });
    }
  }

  void _resetUploadStages() {
    for (final item in _pickedFiles) {
      item.stage = _FileUploadStage.idle;
    }
  }

  Future<void> _submitText() async {
    final l10n = AppLocalizations.of(context)!;
    final html = plainTextToHtml(_textController.text);
    if (html.isEmpty) {
      setState(() => _validationError = l10n.submitTextRequired);
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
      _submitError = null;
    });

    try {
      await ref
          .read(assignmentsActionsProvider.notifier)
          .submitText(widget.courseId, widget.assignmentId, html);
      if (!mounted) return;
      _onSubmitSuccess();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = localizedAssignmentError(l10n, error);
      });
    }
  }

  Future<void> _submitUrl() async {
    final l10n = AppLocalizations.of(context)!;
    final uri = parseSubmissionUrl(_urlController.text);
    if (uri == null) {
      setState(() => _validationError = l10n.submitUrlInvalid);
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
      _submitError = null;
    });

    try {
      await ref
          .read(assignmentsActionsProvider.notifier)
          .submitUrl(widget.courseId, widget.assignmentId, uri);
      if (!mounted) return;
      _onSubmitSuccess();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = localizedAssignmentError(l10n, error);
      });
    }
  }

  Future<void> _openTool(Assignment assignment) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _submitting = true;
      _validationError = null;
      _submitError = null;
    });

    try {
      final launchUrl = await ref
          .read(canvasClientProvider)
          .assignments
          .externalToolLaunchUrl(
            courseId: widget.courseId,
            assignment: assignment,
          );
      if (!mounted) return;
      setState(() => _submitting = false);
      unawaited(context.push('/web', extra: launchUrl));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = localizedAssignmentError(l10n, error);
      });
    }
  }

  void _onSubmitSuccess() {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.submitSuccess)));
    context.pop();
  }

  Future<void> _handleSubmit(Assignment assignment, SubmitAction action) async {
    if (_submitting) return;
    switch (action) {
      case SubmitAction.upload:
        await _submitFiles();
      case SubmitAction.text:
        await _submitText();
      case SubmitAction.url:
        await _submitUrl();
      case SubmitAction.openTool:
        await _openTool(assignment);
      case SubmitAction.none:
        return;
    }
  }

  String _actionLabel(AppLocalizations l10n, SubmitAction action) {
    return switch (action) {
      SubmitAction.upload => l10n.submitTypeUpload,
      SubmitAction.text => l10n.submitTypeText,
      SubmitAction.url => l10n.submitTypeUrl,
      SubmitAction.openTool => l10n.submitTypeOpenTool,
      SubmitAction.none => l10n.assignmentNoOnlineSubmission,
    };
  }

  IconData _actionIcon(SubmitAction action) {
    return switch (action) {
      SubmitAction.upload => Icons.upload_file,
      SubmitAction.text => Icons.notes,
      SubmitAction.url => Icons.link,
      SubmitAction.openTool => Icons.open_in_new,
      SubmitAction.none => Icons.block,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final assignmentAsync = ref.watch(assignmentDetailProvider(_key));
    final sessionState = ref
        .watch(canvasSessionProvider)
        .whenOrNull(data: (s) => s);
    final shellShowsLoginBanner =
        sessionState == SessionState.needsInteractiveLogin;

    final snapshot = assignmentAsync.hasValue
        ? assignmentAsync.requireValue
        : null;

    Future<void> handleRetry() {
      return ref
          .read(assignmentsActionsProvider.notifier)
          .refreshDetail(widget.courseId, widget.assignmentId);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.routeSubmitAssignment)),
      body: AsyncValueView<StreamSnapshot<Assignment>>(
        value: assignmentAsync,
        isRefreshing: snapshot?.isRefreshing ?? false,
        cachedAt: snapshot?.updatedAt,
        onRetry: handleRetry,
        onSignIn: shellShowsLoginBanner ? null : _handleSignInAgain,
        data: (feed) {
          final assignment = feed.data;
          final actions = submitActionsFor(assignment)
              .where((action) => action != SubmitAction.none)
              .toList();

          if (actions.isEmpty) {
            return EmptyState(
              icon: Icons.block,
              message: l10n.assignmentNoOnlineSubmission,
            );
          }

          final activeAction =
              _selectedAction != null && actions.contains(_selectedAction)
              ? _selectedAction!
              : actions.first;

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (assignment.name.trim().isNotEmpty) ...[
                        Text(
                          assignment.name.trim(),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (actions.length > 1) ...[
                        Text(
                          l10n.submitMethodLabel,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SegmentedToggle<SubmitAction>(
                          options: [
                            for (final action in actions)
                              SegmentedToggleOption<SubmitAction>(
                                value: action,
                                label: _actionLabel(l10n, action),
                                icon: _actionIcon(action),
                              ),
                          ],
                          selected: activeAction,
                          onChanged: (next) {
                            if (_submitting) return;
                            setState(() {
                              _selectedAction = next;
                              _validationError = null;
                              _submitError = null;
                            });
                          },
                        ),
                        const SizedBox(height: 20),
                      ],
                      switch (activeAction) {
                        SubmitAction.upload => _buildUploadSection(
                          context,
                          l10n,
                          assignment,
                        ),
                        SubmitAction.text => _buildTextSection(context, l10n),
                        SubmitAction.url => _buildUrlSection(context, l10n),
                        SubmitAction.openTool => _buildOpenToolSection(
                          context,
                          l10n,
                        ),
                        SubmitAction.none => const SizedBox.shrink(),
                      },
                      if (_submitError != null) ...[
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
                                    _submitError!,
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
                        onPressed: _submitting
                            ? null
                            : () => unawaited(
                                _handleSubmit(assignment, activeAction),
                              ),
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                activeAction == SubmitAction.openTool
                                    ? Icons.open_in_new
                                    : Icons.send,
                              ),
                        label: Text(
                          _submitting
                              ? l10n.submitSubmitting
                              : activeAction == SubmitAction.openTool
                              ? (assignment.isNewQuiz
                                    ? l10n.assignmentOpenQuizAction
                                    : l10n.assignmentOpenToolAction)
                              : l10n.submitButton,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUploadSection(
    BuildContext context,
    AppLocalizations l10n,
    Assignment assignment,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extensions = _normalizedExtensions(assignment);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: (_submitting || _pickingFiles)
              ? null
              : () => unawaited(_pickFiles(assignment)),
          icon: const Icon(Icons.attach_file),
          label: Text(
            _pickedFiles.isEmpty
                ? l10n.submitPickFiles
                : l10n.submitAddMoreFiles,
          ),
        ),
        if (extensions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.submitAllowedExtensions(extensions.join(', ')),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (_validationError != null) ...[
          const SizedBox(height: 8),
          Text(
            _validationError!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_pickedFiles.isEmpty)
          Card.outlined(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                l10n.submitNoFilesSelected,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          for (var i = 0; i < _pickedFiles.length; i++) ...[
            _PickedFileTile(
              item: _pickedFiles[i],
              submitting: _submitting,
              onRemove: () => _removeFile(i),
            ),
            if (i < _pickedFiles.length - 1) const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _buildTextSection(BuildContext context, AppLocalizations l10n) {
    return TextField(
      controller: _textController,
      enabled: !_submitting,
      minLines: 6,
      maxLines: 14,
      keyboardType: TextInputType.multiline,
      decoration: InputDecoration(
        labelText: l10n.submitTextLabel,
        hintText: l10n.submitTextHint,
        errorText: _validationError,
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) {
        if (_validationError != null || _submitError != null) {
          setState(() {
            _validationError = null;
            _submitError = null;
          });
        }
      },
    );
  }

  Widget _buildUrlSection(BuildContext context, AppLocalizations l10n) {
    return TextField(
      controller: _urlController,
      enabled: !_submitting,
      keyboardType: TextInputType.url,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: l10n.submitUrlLabel,
        hintText: l10n.submitUrlHint,
        errorText: _validationError,
        prefixIcon: const Icon(Icons.link),
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) {
        if (_validationError != null || _submitError != null) {
          setState(() {
            _validationError = null;
            _submitError = null;
          });
        }
      },
    );
  }

  Widget _buildOpenToolSection(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.open_in_browser, color: colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.courseTabExternalHint,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickedFileTile extends StatelessWidget {
  const _PickedFileTile({
    required this.item,
    required this.submitting,
    required this.onRemove,
  });

  final _PickedUploadFile item;
  final bool submitting;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final sizeLabel = item.sizeBytes != null
        ? formatFileSize(item.sizeBytes!)
        : null;
    final stageLabel = switch (item.stage) {
      _FileUploadStage.idle => null,
      _FileUploadStage.waiting => l10n.submitFileWaiting,
      _FileUploadStage.uploading => l10n.submitFileUploading,
      _FileUploadStage.uploaded => l10n.submitFileUploaded,
    };

    final subtitleParts = <String>[
      ?sizeLabel,
      ?stageLabel,
    ];

    final showIndeterminateBar =
        submitting &&
        (item.stage == _FileUploadStage.waiting ||
            item.stage == _FileUploadStage.uploading);

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(
              item.stage == _FileUploadStage.uploaded
                  ? Icons.check_circle
                  : Icons.insert_drive_file_outlined,
              color: item.stage == _FileUploadStage.uploaded
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            title: Text(
              item.file.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: subtitleParts.isNotEmpty
                ? Text(
                    subtitleParts.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  )
                : null,
            trailing: submitting
                ? null
                : IconButton(
                    tooltip: l10n.submitRemoveFile,
                    icon: const Icon(Icons.close),
                    onPressed: onRemove,
                  ),
          ),
          if (showIndeterminateBar)
            const LinearProgressIndicator(minHeight: 3),
        ],
      ),
    );
  }
}

class _FileReadFailure implements Exception {
  const _FileReadFailure();
}
