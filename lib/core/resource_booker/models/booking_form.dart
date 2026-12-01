enum BookingFormFieldKind {
  text,
  number,
  yesNo,
  singleSelection,
  multipleSelections,
  email,
}

class BookingFormOption {
  const BookingFormOption({required this.id, required this.label});

  final String id;
  final String label;

  factory BookingFormOption.fromJson(Map<String, Object?> json) {
    final id = json['Identity'] ?? json['Id'] ?? json['Value'] ?? json['Name'];
    final label = json['Name'] ?? json['Label'] ?? json['Text'] ?? id;
    return BookingFormOption(id: '${id ?? ''}', label: '${label ?? ''}');
  }
}

class BookingFormField {
  const BookingFormField({
    required this.identity,
    required this.label,
    required this.kind,
    this.required = false,
    this.options = const [],
    this.value,
    this.raw = const {},
  });

  final String identity;
  final String label;
  final BookingFormFieldKind kind;
  final bool required;
  final List<BookingFormOption> options;
  final Object? value;
  final Map<String, Object?> raw;

  BookingFormField withValue(Object? nextValue) {
    return BookingFormField(
      identity: identity,
      label: label,
      kind: kind,
      required: required,
      options: options,
      value: nextValue,
      raw: raw,
    );
  }

  Map<String, Object?> toFilledJson() {
    return {
      ...raw,
      'Value': value,
    };
  }

  factory BookingFormField.fromJson(Map<String, Object?> json) {
    final rawOptions = json['Options'] ?? json['ListItems'] ?? json['Items'];
    return BookingFormField(
      identity: (json['Identity'] as String?) ?? '',
      label: (json['Label'] as String?) ?? (json['Name'] as String?) ?? '',
      kind: _parseKind(json['FieldType'] ?? json['Type']),
      required: (json['Required'] as bool?) ??
          (json['IsRequired'] as bool?) ??
          false,
      options: [
        if (rawOptions is List)
          for (final item in rawOptions)
            if (item is Map)
              BookingFormOption.fromJson(item.cast<String, Object?>())
            else if (item is String)
              BookingFormOption(id: item, label: item),
      ],
      value: json['Value'] ?? json['DefaultValue'],
      raw: Map<String, Object?>.of(json),
    );
  }

  static BookingFormFieldKind _parseKind(Object? raw) {
    final text = '$raw'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return switch (text) {
      'number' || 'numeric' || '1' => BookingFormFieldKind.number,
      'yesno' || 'boolean' || 'bool' || '2' => BookingFormFieldKind.yesNo,
      'singleselection' || 'dropdown' || 'select' || '3' =>
        BookingFormFieldKind.singleSelection,
      'multipleselections' || 'multiselect' || 'checkboxlist' || '4' =>
        BookingFormFieldKind.multipleSelections,
      'email' || '5' => BookingFormFieldKind.email,
      _ => BookingFormFieldKind.text,
    };
  }
}

class BookingFormSection {
  const BookingFormSection({
    required this.identity,
    required this.title,
    required this.fields,
    this.raw = const {},
  });

  final String identity;
  final String title;
  final List<BookingFormField> fields;
  final Map<String, Object?> raw;

  factory BookingFormSection.fromJson(Map<String, Object?> json) {
    final rawFields = json['Fields'] ?? json['FormFields'];
    return BookingFormSection(
      identity: (json['Identity'] as String?) ?? '',
      title: (json['Title'] as String?) ?? (json['Name'] as String?) ?? '',
      fields: [
        if (rawFields is List)
          for (final f in rawFields)
            if (f is Map) BookingFormField.fromJson(f.cast<String, Object?>()),
      ],
      raw: Map<String, Object?>.of(json),
    );
  }

  Map<String, Object?> toFilledJson(Map<String, Object?> valuesByFieldId) {
    final updated = [
      for (final f in fields)
        valuesByFieldId.containsKey(f.identity)
            ? f.withValue(valuesByFieldId[f.identity]).toFilledJson()
            : f.toFilledJson(),
    ];
    return {
      ...raw,
      if (raw.containsKey('FormFields')) 'FormFields': updated else 'Fields': updated,
    };
  }
}

class BookingForm {
  const BookingForm({
    required this.identity,
    required this.sections,
    this.raw = const {},
  });

  final String identity;
  final List<BookingFormSection> sections;
  final Map<String, Object?> raw;

  factory BookingForm.fromJson(Map<String, Object?> json) {
    final rawSections = json['Sections'] ?? json['FormSections'];
    return BookingForm(
      identity: (json['Identity'] as String?) ?? '',
      sections: [
        if (rawSections is List)
          for (final s in rawSections)
            if (s is Map)
              BookingFormSection.fromJson(s.cast<String, Object?>()),
      ],
      raw: Map<String, Object?>.of(json),
    );
  }

  Map<String, Object?> buildFormValue(Map<String, Object?> valuesByFieldId) {
    final updated = [
      for (final s in sections) s.toFilledJson(valuesByFieldId),
    ];
    return {
      ...raw,
      if (raw.containsKey('FormSections'))
        'FormSections': updated
      else
        'Sections': updated,
    };
  }
}
