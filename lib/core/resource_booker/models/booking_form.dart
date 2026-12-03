enum BookingFormFieldKind {
  attachment,
  label,
  multipleChoice,
  numeric,
  singleChoice,
  textbox,
  url,
  unknown,
}

BookingFormFieldKind _kindFromFieldType(Object? raw) {
  final type = (raw as num?)?.toInt();
  return switch (type) {
    0 => BookingFormFieldKind.attachment,
    1 => BookingFormFieldKind.label,
    2 => BookingFormFieldKind.multipleChoice,
    3 => BookingFormFieldKind.numeric,
    4 => BookingFormFieldKind.singleChoice,
    5 => BookingFormFieldKind.textbox,
    6 => BookingFormFieldKind.url,
    _ => BookingFormFieldKind.unknown,
  };
}

class BookingFormOption {
  const BookingFormOption({required this.value, required this.text});

  final String value;
  final String text;

  factory BookingFormOption.fromJson(Map<String, Object?> json) {
    return BookingFormOption(
      value: (json['Value'] as String?) ?? '',
      text: (json['Text'] as String?) ?? (json['Value'] as String?) ?? '',
    );
  }
}

class BookingFormField {
  const BookingFormField({
    required this.identity,
    required this.rank,
    required this.kind,
    this.description = '',
    this.shortDescription = '',
    this.isMandatory = false,
    this.isActive = true,
    this.defaultValue,
    this.items = const [],
    this.singleChoiceType = 0,
    this.minimum,
    this.maximum,
    this.isMinMaxRestricted = false,
    this.allowDecimal = false,
    this.maxDecimalPlaces = 0,
    this.url,
    this.text,
  });

  final String identity;
  final int rank;
  final BookingFormFieldKind kind;
  final String description;
  final String shortDescription;
  final bool isMandatory;
  final bool isActive;
  final Object? defaultValue;
  final List<BookingFormOption> items;
  final int singleChoiceType;
  final num? minimum;
  final num? maximum;
  final bool isMinMaxRestricted;
  final bool allowDecimal;
  final int maxDecimalPlaces;
  final String? url;
  final String? text;

  bool get isReadOnly =>
      kind == BookingFormFieldKind.label || kind == BookingFormFieldKind.url;

  factory BookingFormField.fromJson(Map<String, Object?> json) {
    final rawItems = json['Items'];
    return BookingFormField(
      identity: (json['Identity'] as String?) ?? '',
      rank: (json['Rank'] as num?)?.toInt() ?? 0,
      kind: _kindFromFieldType(json['FieldType']),
      description: (json['Description'] as String?) ?? '',
      shortDescription: (json['ShortDescription'] as String?) ?? '',
      isMandatory: (json['IsMandatory'] as bool?) ?? false,
      isActive: (json['IsActive'] as bool?) ?? true,
      defaultValue: json['DefaultValue'],
      items: [
        if (rawItems is List)
          for (final item in rawItems)
            if (item is Map)
              BookingFormOption.fromJson(item.cast<String, Object?>()),
      ],
      singleChoiceType: (json['SingleChoiceType'] as num?)?.toInt() ?? 0,
      minimum: json['Minimum'] as num?,
      maximum: json['Maximum'] as num?,
      isMinMaxRestricted: (json['IsMinMaxRestricted'] as bool?) ?? false,
      allowDecimal: (json['AllowDecimal'] as bool?) ?? false,
      maxDecimalPlaces: (json['MaxDecimalPlaces'] as num?)?.toInt() ?? 0,
      url: json['Url'] as String?,
      text: json['Text'] as String?,
    );
  }

  Map<String, Object?> _toFormValue(Map<String, Object?> valuesByFieldId) {
    final provided = valuesByFieldId[identity];
    final values = switch (kind) {
      BookingFormFieldKind.multipleChoice => provided is List
          ? provided
          : provided == null
              ? (defaultValue is List ? defaultValue as List : const [])
              : [provided],
      BookingFormFieldKind.url => [url, text],
      BookingFormFieldKind.label => [description],
      _ => [provided ?? defaultValue],
    };

    return {
      'Identity': identity,
      'Rank': rank,
      'Description': description,
      'FieldType': kind.index,
      'ShortDescription': shortDescription,
      'Values': values,
    };
  }
}

class BookingFormSection {
  const BookingFormSection({
    required this.identity,
    required this.name,
    required this.rank,
    required this.fields,
  });

  final String identity;
  final String name;
  final int rank;
  final List<BookingFormField> fields;

  factory BookingFormSection.fromJson(Map<String, Object?> json) {
    final rawFields = json['Fields'];
    final fields = [
      if (rawFields is List)
        for (final field in rawFields)
          if (field is Map)
            BookingFormField.fromJson(field.cast<String, Object?>()),
    ]..sort((a, b) => a.rank.compareTo(b.rank));
    return BookingFormSection(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      rank: (json['Rank'] as num?)?.toInt() ?? 0,
      fields: fields,
    );
  }

  Map<String, Object?>? buildFormValue(Map<String, Object?> valuesByFieldId) {
    final fields = [
      for (final field in this.fields)
        if (field.isActive) field._toFormValue(valuesByFieldId),
    ];
    if (fields.isEmpty) return null;
    return {
      'Identity': identity,
      'Name': name,
      'Rank': rank,
      'Fields': fields,
    };
  }
}

class BookingForm {
  const BookingForm({
    required this.identity,
    required this.name,
    required this.sections,
  });

  final String identity;
  final String name;
  final List<BookingFormSection> sections;

  bool get needsWebFallback {
    for (final section in sections) {
      for (final field in section.fields) {
        if (!field.isActive) continue;
        if (field.kind == BookingFormFieldKind.attachment ||
            field.kind == BookingFormFieldKind.unknown) {
          return true;
        }
      }
    }
    return false;
  }

  factory BookingForm.fromJson(Map<String, Object?> json) {
    final rawSections = json['Sections'];
    return BookingForm(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      sections: [
        if (rawSections is List)
          for (final section in rawSections)
            if (section is Map)
              BookingFormSection.fromJson(section.cast<String, Object?>()),
      ],
    );
  }

  Map<String, Object?> buildFormValue(Map<String, Object?> valuesByFieldId) {
    return {
      'Identity': identity,
      'Name': name,
      'Sections': [
        for (final section in sections)
          ?section.buildFormValue(valuesByFieldId),
      ],
    };
  }
}
