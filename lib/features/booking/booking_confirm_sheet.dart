import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/window_size.dart';
import 'package:url_launcher/url_launcher.dart';

import 'booking_providers.dart';
import 'booking_time.dart';
import 'rb_html.dart';

const String _webUrl = 'https://resourcebooker.manchester.ac.uk/';

Future<String?> showBookingConfirm(
  BuildContext context, {
  required BookingType type,
  required RbResource resource,
  required int? capacity,
  required TimeRange range,
}) {
  final compact =
      windowClassFor(MediaQuery.sizeOf(context).width) == WindowClass.compact;
  final content = _BookingConfirmContent(
    type: type,
    resource: resource,
    capacity: capacity,
    range: range,
  );

  if (compact) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.92,
          ),
          child: content,
        ),
      ),
    );
  }

  return showDialog<String>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85,
        ),
        child: content,
      ),
    ),
  );
}

class _BookingConfirmContent extends ConsumerStatefulWidget {
  const _BookingConfirmContent({
    required this.type,
    required this.resource,
    required this.capacity,
    required this.range,
  });

  final BookingType type;
  final RbResource resource;
  final int? capacity;
  final TimeRange range;

  @override
  ConsumerState<_BookingConfirmContent> createState() =>
      _BookingConfirmContentState();
}

class _BookingConfirmContentState
    extends ConsumerState<_BookingConfirmContent> {
  final TextEditingController _titleController = TextEditingController();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, Object?> _values = {};
  Future<BookingForm?>? _formFuture;
  BookingForm? _form;
  String? _preparedFormId;
  bool _titleSeeded = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadForm();
  }

  void _loadForm() {
    final formId = widget.type.bookingFormId;
    _formFuture = formId == null
        ? null
        : ref.read(rbClientProvider).bookingForm(formId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_titleSeeded) {
      _titleController.text =
          AppLocalizations.of(context)!.bookingDefaultTitle;
      _titleSeeded = true;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _prepare(BookingForm form) {
    if (_preparedFormId == form.identity) return;
    _preparedFormId = form.identity;
    _form = form;
    for (final section in form.sections) {
      for (final field in section.fields) {
        if (!field.isActive) continue;
        switch (field.kind) {
          case BookingFormFieldKind.numeric:
          case BookingFormFieldKind.textbox:
            _controllers.putIfAbsent(
              field.identity,
              () => TextEditingController(
                text: field.defaultValue?.toString() ?? '',
              ),
            );
          case BookingFormFieldKind.singleChoice:
            if (field.defaultValue is String) {
              _values.putIfAbsent(field.identity, () => field.defaultValue);
            }
          case BookingFormFieldKind.multipleChoice:
            if (field.defaultValue is List) {
              _values.putIfAbsent(field.identity, () {
                return [
                  for (final value in field.defaultValue! as List)
                    '$value',
                ];
              });
            }
          case BookingFormFieldKind.attachment:
          case BookingFormFieldKind.label:
          case BookingFormFieldKind.url:
          case BookingFormFieldKind.unknown:
            break;
        }
      }
    }
  }

  String _fieldLabel(BookingFormField field) {
    if (field.shortDescription.isNotEmpty) return field.shortDescription;
    return field.description;
  }

  String? _validate(BookingForm form, AppLocalizations l10n) {
    for (final section in form.sections) {
      for (final field in section.fields) {
        if (!field.isActive) continue;
        final label = _fieldLabel(field);
        switch (field.kind) {
          case BookingFormFieldKind.numeric:
            final text = _controllers[field.identity]?.text.trim() ?? '';
            if (field.isMandatory && text.isEmpty) {
              return l10n.bookingFieldRequired(label);
            }
            if (text.isEmpty) continue;
            final value = field.allowDecimal
                ? num.tryParse(text)
                : int.tryParse(text);
            if (value == null) return l10n.bookingFieldInvalid(label);
            if (field.isMinMaxRestricted) {
              final min = field.minimum;
              final max = field.maximum;
              if ((min != null && value < min) ||
                  (max != null && value > max)) {
                return l10n.bookingFieldRange(
                  label,
                  '${min ?? ''}',
                  '${max ?? ''}',
                );
              }
            }
          case BookingFormFieldKind.textbox:
            final text = _controllers[field.identity]?.text.trim() ?? '';
            if (field.isMandatory && text.isEmpty) {
              return l10n.bookingFieldRequired(label);
            }
          case BookingFormFieldKind.singleChoice:
            if (field.isMandatory && _values[field.identity] == null) {
              return l10n.bookingFieldRequired(label);
            }
          case BookingFormFieldKind.multipleChoice:
            final selected = _values[field.identity];
            if (field.isMandatory &&
                (selected is! List || selected.isEmpty)) {
              return l10n.bookingFieldRequired(label);
            }
          case BookingFormFieldKind.attachment:
          case BookingFormFieldKind.label:
          case BookingFormFieldKind.url:
          case BookingFormFieldKind.unknown:
            break;
        }
      }
    }
    return null;
  }

  void _collectValues(BookingForm form, Map<String, Object?> values) {
    for (final section in form.sections) {
      for (final field in section.fields) {
        if (!field.isActive) continue;
        switch (field.kind) {
          case BookingFormFieldKind.numeric:
            final text = _controllers[field.identity]?.text.trim() ?? '';
            if (text.isEmpty) continue;
            values[field.identity] = field.allowDecimal
                ? num.tryParse(text)
                : int.tryParse(text);
          case BookingFormFieldKind.textbox:
            values[field.identity] =
                _controllers[field.identity]?.text.trim() ?? '';
          case BookingFormFieldKind.singleChoice:
          case BookingFormFieldKind.multipleChoice:
            final value = _values[field.identity];
            if (value != null) values[field.identity] = value;
          case BookingFormFieldKind.attachment:
          case BookingFormFieldKind.label:
          case BookingFormFieldKind.url:
          case BookingFormFieldKind.unknown:
            break;
        }
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l10n.bookingTitleRequired);
      return;
    }
    final form = _form;
    if (form != null) {
      final error = _validate(form, l10n);
      if (error != null) {
        setState(() => _error = error);
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final client = ref.read(rbClientProvider);
      final day = LondonDay.of(widget.range.start);
      final key = (
        widget.type.identity,
        widget.resource.identity,
        day,
      );
      ref.invalidate(roomDayProvider(key));
      final segments = await ref.read(roomDayProvider(key).future);
      if (!mounted) return;
      if (!isRangeFree(segments, widget.range)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(l10n.bookingSlotTaken)),
        );
        Navigator.of(context).pop();
        return;
      }

      final values = <String, Object?>{};
      if (form != null) _collectValues(form, values);
      final booking = NewBooking(
        bookingTypeId: widget.type.identity,
        name: title,
        start: widget.range.start,
        end: widget.range.end,
        resources: [
          NewBookingResource(
            identity: widget.resource.identity,
            resourceRestrictionIdentity: widget.type.primaryRule?.identity,
          ),
        ],
        form: form,
        formValues: values,
      );

      final warnings = await client.validateBooking(booking);
      if (!mounted) return;
      if (warnings.isNotEmpty) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.bookingWarningsTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.bookingWarningsBody),
                const SizedBox(height: 12),
                for (final warning in warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('• ${warning.message}'),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.bookingWarningsContinue),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (proceed != true) {
          setState(() => _submitting = false);
          return;
        }
      }

      final created = await client.createBooking(booking);
      if (!mounted) return;
      Navigator.of(context).pop(created.identity);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = switch (error) {
          ServerRejectedException(:final message) when message.isNotEmpty =>
            message,
          NeedsLoginException() => l10n.errorNeedsLogin,
          OfflineException() => l10n.errorOffline,
          _ => l10n.bookingGenericError,
        };
      });
    }
  }

  Future<void> _launch(String? url) async {
    if (url == null) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref
        .watch(rbInstitutionSettingsProvider)
        .asData
        ?.value ??
        const RbInstitutionSettings();

    if (_formFuture == null) {
      return _content(context, l10n, settings, null);
    }
    return FutureBuilder<BookingForm?>(
      future: _formFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _frame(
            context,
            l10n,
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return _frame(
            context,
            l10n,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.bookingFormLoadFailed),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _form = null;
                    _preparedFormId = null;
                    _loadForm();
                  }),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          );
        }
        final form = snapshot.data;
        if (form != null) _prepare(form);
        if (form != null && form.needsWebFallback) {
          return _webFallback(context, l10n);
        }
        return _content(context, l10n, settings, form);
      },
    );
  }

  Widget _frame(BuildContext context, AppLocalizations l10n, Widget child) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.bookingConfirmTitle,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }

  Widget _webFallback(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return _frame(
      context,
      l10n,
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.bookingWebFallbackTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(l10n.bookingWebFallbackBody),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _launch(_webUrl),
              icon: const Icon(Icons.open_in_browser),
              label: Text(l10n.bookingOpenInWeb),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    RbInstitutionSettings settings,
    BookingForm? form,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateText = DateFormat.yMMMd(l10n.localeName).format(
      toLondonWallClock(widget.range.start),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.bookingConfirmTitle,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.resource.name,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        label: l10n.bookingDateLabel,
                        value: dateText,
                      ),
                      _InfoRow(
                        label: l10n.bookingTimeLabel,
                        value: _rangeText(widget.range),
                      ),
                      if (widget.capacity != null)
                        _InfoRow(
                          label: l10n.bookingCapacityLabel,
                          value: '${widget.capacity}',
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  maxLength: settings.maxBookingTitleTextLength,
                  enabled: !_submitting,
                  decoration: InputDecoration(
                    labelText: l10n.bookingTitleLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (widget.type.alertMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: RbHtml(html: widget.type.alertMessage!),
                  ),
                if (form != null)
                  for (final section in form.sections) ...[
                    if (form.sections.length > 1 && section.name.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: Text(
                          section.name,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    for (final field in section.fields)
                      if (field.isActive)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _formField(
                            context,
                            l10n,
                            settings,
                            field,
                          ),
                        ),
                  ],
                if (widget.type.infoMessage != null) ...[
                  const SizedBox(height: 4),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 12),
                    title: Text(l10n.bookingInfoTitle),
                    children: [RbHtml(html: widget.type.infoMessage!)],
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.bookingSubmit),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _formField(
    BuildContext context,
    AppLocalizations l10n,
    RbInstitutionSettings settings,
    BookingFormField field,
  ) {
    final label = _fieldLabel(field);
    switch (field.kind) {
      case BookingFormFieldKind.label:
        return Text(field.description);
      case BookingFormFieldKind.url:
        final url = field.url;
        return TextButton.icon(
          onPressed: url == null ? null : () => _launch(url),
          icon: const Icon(Icons.link),
          label: Text(
            field.text?.isNotEmpty == true ? field.text! : (url ?? ''),
          ),
        );
      case BookingFormFieldKind.numeric:
        return TextField(
          controller: _controllers[field.identity],
          enabled: !_submitting,
          keyboardType: TextInputType.numberWithOptions(
            decimal: field.allowDecimal,
          ),
          decoration: InputDecoration(
            labelText: label,
            helperText: field.description == label ? null : field.description,
            border: const OutlineInputBorder(),
          ),
        );
      case BookingFormFieldKind.textbox:
        return TextField(
          controller: _controllers[field.identity],
          enabled: !_submitting,
          maxLength: settings.maxBookingFormTextLength,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: label,
            helperText: field.description == label ? null : field.description,
            border: const OutlineInputBorder(),
          ),
        );
      case BookingFormFieldKind.singleChoice:
        if (field.singleChoiceType == 1) {
          return RadioGroup<String>(
            groupValue: _values[field.identity] as String?,
            onChanged: (value) {
              if (value == null) return;
              setState(() => _values[field.identity] = value);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                for (final item in field.items)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: item.value,
                    title: Text(item.text),
                  ),
              ],
            ),
          );
        }
        return DropdownButtonFormField<String>(
          key: ValueKey('${field.identity}-${_values[field.identity]}'),
          initialValue: _values[field.identity] as String?,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: label,
            helperText: field.description == label ? null : field.description,
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final item in field.items)
              DropdownMenuItem(value: item.value, child: Text(item.text)),
          ],
          onChanged: _submitting
              ? null
              : (value) {
                  if (value == null) return;
                  setState(() => _values[field.identity] = value);
                },
        );
      case BookingFormFieldKind.multipleChoice:
        final selected =
            ((_values[field.identity] as List?) ?? const []).cast<String>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            for (final item in field.items)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: selected.contains(item.value),
                title: Text(item.text),
                onChanged: _submitting
                    ? null
                    : (checked) {
                        final next = [...selected];
                        if (checked == true) {
                          if (!next.contains(item.value)) next.add(item.value);
                        } else {
                          next.remove(item.value);
                        }
                        setState(() => _values[field.identity] = next);
                      },
              ),
          ],
        );
      case BookingFormFieldKind.attachment:
      case BookingFormFieldKind.unknown:
        return Text(l10n.bookingFormLoadFailed);
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

String _rangeText(TimeRange range) {
  String clock(DateTime instant) {
    final wall = toLondonWallClock(instant);
    return '${wall.hour.toString().padLeft(2, '0')}:'
        '${wall.minute.toString().padLeft(2, '0')}';
  }

  return '${clock(range.start)}–${clock(range.end)}';
}
