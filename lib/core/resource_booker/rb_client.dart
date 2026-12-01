import '../common/errors.dart';
import 'models/booking.dart';
import 'models/booking_form.dart';
import 'models/booking_type.dart';
import 'models/busy_time.dart';
import 'models/institution_settings.dart';
import 'models/profile.dart';
import 'models/resource.dart';
import 'rb_http.dart';

/// Client for University of Manchester Resource Booker (Scientia v4.3).
class RbClient {
  RbClient(this._http);

  final RbHttp _http;

  Future<RbProfile> profile() {
    return _http.get(
      'UserProfile',
      (json) => RbProfile.fromJson(_asMap(json)),
    );
  }

  Future<RbInstitutionSettings> institutionSettings() {
    return _http.get(
      'InstitutionSettings/',
      (json) => RbInstitutionSettings.fromJson(_asMap(json)),
    );
  }

  Future<List<BookingType>> bookingTypes() {
    return _http.get(
      'BookingTypes',
      (json) => _asList(json, BookingType.fromJson),
    );
  }

  Future<List<RbResource>> searchResources(
    String bookingTypeId, {
    String query = '',
    AvailabilityFilter? availability,
    int pageSize = 20,
    List<String> alreadyLoaded = const [],
  }) {
    final body = <String, Object?>{
      'Query': query,
      'ItemsPerPage': pageSize,
      'Properties': const [],
      'ResourceGroupIds': null,
      'LoadedIdentities': alreadyLoaded,
      'ResourceGroupIdentities': const [],
      ...?availability?.toRequestFields(),
    };
    return _http.postJson(
      'BookingTypes/$bookingTypeId/BookableResourceGroupsAndResources',
      (json) {
        final map = _asMap(json);
        return _asList(map['Resources'], RbResource.fromJson);
      },
      data: body,
    );
  }

  Future<List<BusyTime>> busyTimes(
    String bookingTypeId,
    String resourceId,
    DateTime start,
    DateTime end,
  ) {
    return _http.get(
      'BookingTypes/$bookingTypeId/Resources/$resourceId/BusyTimes',
      (json) => _asList(json, BusyTime.fromJson),
      query: {
        'StartDate': start.toUtc().toIso8601String(),
        'EndDate': end.toUtc().toIso8601String(),
        'ForceResync': false,
        'IncludeBookingTypes': false,
        'IncludeConcurrencyGroups': false,
        'IncludeLinkedAvailability': false,
        'ExcludeExamEvents': false,
      },
    );
  }

  Future<BookingForm?> bookingForm(String bookingTypeId) {
    return _http.get(
      'BookingTypes/$bookingTypeId/BookingForm',
      (json) => json == null ? null : BookingForm.fromJson(_asMap(json)),
    );
  }

  Future<List<RuleWarning>> validateBooking(NewBooking booking) {
    return _http.postJson(
      'BookingTypes/${booking.bookingTypeId}/BookingRequestsGetRulesWarningsValidation',
      (json) {
        if (json == null) return const [];
        if (json is List) return _asList(json, RuleWarning.fromJson);
        if (json is Map && json['Warnings'] is List) {
          return _asList(json['Warnings'], RuleWarning.fromJson);
        }
        return const [];
      },
      data: booking.toJson(),
    );
  }

  Future<Booking> createBooking(NewBooking booking) {
    return _http.postJson(
      'BookingTypes/${booking.bookingTypeId}/BookingRequests',
      (json) => Booking.fromJson(_asMap(json)),
      data: booking.toJson(),
    );
  }

  Future<List<Booking>> myBookings() {
    return _http.get(
      'BookingRequests',
      (json) => _asList(json, Booking.fromJson),
    );
  }

  Future<void> cancelBooking(String bookingId, {String? note}) {
    return _http.postForm(
      'BookingRequests/Cancel/$bookingId',
      fields: {'Note': ?note},
    );
  }

  Map<String, Object?> _asMap(Object? raw) {
    if (raw is Map<String, Object?>) return raw;
    if (raw is Map) return raw.cast<String, Object?>();
    throw const ServiceFailureException(
      'Expected JSON object from Resource Booker',
    );
  }

  List<T> _asList<T>(
    Object? raw,
    T Function(Map<String, Object?>) parseItem,
  ) {
    if (raw is! List) {
      throw const ServiceFailureException(
        'Expected JSON array from Resource Booker',
      );
    }
    return [
      for (final item in raw) parseItem(_asMap(item)),
    ];
  }
}
