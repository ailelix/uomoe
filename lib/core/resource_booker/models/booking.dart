import 'booking_form.dart';

class Occurrence {
  const Occurrence({
    required this.id,
    required this.start,
    required this.end,
  });

  final String id;
  final DateTime start;
  final DateTime end;

  factory Occurrence.fromJson(Map<String, Object?> json) {
    return Occurrence(
      id: (json['Identity'] as String?) ?? '${json['Id'] ?? ''}',
      start: DateTime.parse(json['StartDateTime'] as String),
      end: DateTime.parse(json['EndDateTime'] as String),
    );
  }
}

class BookingResourceRef {
  const BookingResourceRef({
    required this.identity,
    this.name = '',
    this.resourceRestrictionIdentity,
  });

  final String identity;
  final String name;
  final String? resourceRestrictionIdentity;

  factory BookingResourceRef.fromJson(Map<String, Object?> json) {
    return BookingResourceRef(
      identity: (json['Identity'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      resourceRestrictionIdentity:
          json['ResourceRestrictionIdentity'] as String?,
    );
  }
}

class Booking {
  const Booking({
    required this.identity,
    this.reference = '',
    this.name = '',
    this.description,
    this.status = '',
    required this.start,
    required this.end,
    this.canCancel = false,
    this.canEdit = false,
    this.occurrences = const [],
    this.resources = const [],
  });

  final String identity;
  final String reference;
  final String name;
  final String? description;
  final String status;
  final DateTime start;
  final DateTime end;
  final bool canCancel;
  final bool canEdit;
  final List<Occurrence> occurrences;
  final List<BookingResourceRef> resources;

  factory Booking.fromJson(Map<String, Object?> json) {
    final rawOcc = json['Occurrences'];
    final rawRes = json['Resources'];
    return Booking(
      identity: (json['Identity'] as String?) ?? '',
      reference: (json['Reference'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      description: json['Description'] as String?,
      status: (json['Status'] as String?) ?? '',
      start: DateTime.parse(json['StartDateTime'] as String),
      end: DateTime.parse(json['EndDateTime'] as String),
      canCancel: (json['CanCancel'] as bool?) ?? false,
      canEdit: (json['CanEdit'] as bool?) ?? false,
      occurrences: [
        if (rawOcc is List)
          for (final o in rawOcc)
            if (o is Map) Occurrence.fromJson(o.cast<String, Object?>()),
      ],
      resources: [
        if (rawRes is List)
          for (final r in rawRes)
            if (r is Map)
              BookingResourceRef.fromJson(r.cast<String, Object?>()),
      ],
    );
  }
}

class RbRuleMessage {
  const RbRuleMessage({
    this.key,
    required this.message,
    this.params = const {},
  });

  final String? key;
  final String message;
  final Map<String, Object?> params;

  factory RbRuleMessage.fromJson(Map<String, Object?> json) {
    final rawParams = json['ExceptionMessageParams'];
    return RbRuleMessage(
      key: json['ExceptionMessageKey'] as String?,
      message: (json['ExceptionMessage'] as String?) ?? '',
      params: rawParams is Map
          ? rawParams.cast<String, Object?>()
          : const {},
    );
  }
}

class NewBookingResource {
  const NewBookingResource({
    required this.identity,
    this.resourceRestrictionIdentity,
    this.isPrimary = true,
  });

  final String identity;
  final String? resourceRestrictionIdentity;
  final bool isPrimary;

  Map<String, Object?> toJson() => {
        'Identity': identity,
        'ResourceRestrictionIdentity': resourceRestrictionIdentity,
        'IsPrimary': isPrimary,
      };
}

class NewBooking {
  const NewBooking({
    required this.bookingTypeId,
    required this.name,
    this.description = '',
    required this.start,
    required this.end,
    required this.resources,
    this.form,
    this.formValues = const {},
  });

  final String bookingTypeId;
  final String name;
  final String description;
  final DateTime start;
  final DateTime end;
  final List<NewBookingResource> resources;
  final BookingForm? form;
  final Map<String, Object?> formValues;

  Map<String, Object?> toJson({int maxTitleLength = 255}) {
    final trimmedName = name.trim();
    final safeName = trimmedName.length <= maxTitleLength
        ? trimmedName
        : trimmedName.substring(0, maxTitleLength);

    return {
      'Name': safeName,
      'Description': description,
      'StartDateTime': _minuteIso(start),
      'EndDateTime': _minuteIso(end),
      'Timezone': europeLondonOffsetAt(start),
      'AdditionalEmailAddresses': null,
      'Owner': null,
      'BookerName': null,
      'BookerEmailAddress': null,
      'Resources': [for (final r in resources) r.toJson()],
      'RecurrencePattern': null,
      'BookingRequestFormValue': form?.buildFormValue(formValues),
      'Source': 'RB',
      'CopiedFromIdentity': null,
    };
  }

  /// UTC ISO-8601 at minute precision (`yyyy-MM-ddTHH:mm:00Z`), matching the
  /// web client's `moment().startOf('minute').toISOString()`. Always UTC so
  /// the instant is unambiguous whatever the device time zone.
  static String _minuteIso(DateTime dt) {
    final u = dt.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
        'T${two(u.hour)}:${two(u.minute)}:00Z';
  }
}

/// Returns `+01:00` during UK BST (last Sunday of March 01:00 UTC to last
/// Sunday of October 01:00 UTC) and `+00:00` otherwise.
String europeLondonOffsetAt(DateTime dt) {
  final utc = dt.toUtc();
  final year = utc.year;
  final bstStart = _lastSundayOfMonthUtc(year, DateTime.march, hour: 1);
  final bstEnd = _lastSundayOfMonthUtc(year, DateTime.october, hour: 1);
  final inBst = !utc.isBefore(bstStart) && utc.isBefore(bstEnd);
  return inBst ? '+01:00' : '+00:00';
}

DateTime _lastSundayOfMonthUtc(int year, int month, {required int hour}) {
  final lastDay = DateTime.utc(year, month + 1, 0, hour);
  final daysBack = lastDay.weekday % 7; // Sunday == 7 -> 0
  return lastDay.subtract(Duration(days: daysBack));
}
