import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'booking_locations.dart';
import 'booking_time.dart';
import 'floor_plan/floor_plan.dart';
import 'request_pool.dart';

final rbRequestPoolProvider = Provider<RequestPool>(
  (ref) => RequestPool(),
);

final bookingTypesProvider = FutureProvider<List<BookingType>>(
  (ref) => ref.watch(rbClientProvider).bookingTypes(),
);

final rbInstitutionSettingsProvider = FutureProvider<RbInstitutionSettings>(
  (ref) => ref.watch(rbClientProvider).institutionSettings(),
);

final floorPlansProvider = FutureProvider<List<FloorPlanBuilding>>(
  (ref) => loadFloorPlans(rootBundle),
);

class BookingTypeData {
  const BookingTypeData({
    required this.type,
    required this.grid,
    required this.locations,
  });

  final BookingType type;
  final TimeGrid grid;
  final List<BookingLocation> locations;
}

final bookingTypeDataProvider =
    FutureProvider.autoDispose.family<BookingTypeData, String>(
  (ref, bookingTypeId) async {
    final client = ref.watch(rbClientProvider);
    final pool = ref.watch(rbRequestPoolProvider);
    final types = await ref.watch(bookingTypesProvider.future);
    final type = types.firstWhere(
      (candidate) => candidate.identity == bookingTypeId,
      orElse: () => throw StateError('Unknown booking type $bookingTypeId'),
    );
    final settings = await ref.watch(rbInstitutionSettingsProvider.future);
    final plans = await ref.watch(floorPlansProvider.future);

    final resources = await pool.run(
      () => client.allResources(bookingTypeId),
    );
    final groups = await pool.run(
      () => client.resourceGroups(bookingTypeId),
    );

    return BookingTypeData(
      type: type,
      grid: TimeGrid.fromCalendar(type.effectiveCalendar(settings)),
      locations: buildLocations(
        bookingTypeId: bookingTypeId,
        resources: resources,
        groups: groups,
        plans: plans,
      ),
    );
  },
);

/// Resource details are kept for the session (in memory only) because the UI
/// needs capacity when scrolling the timeline.
final resourceDetailProvider =
    FutureProvider.family<RbResourceDetail, (String, String)>(
  (ref, key) {
    final (bookingTypeId, resourceId) = key;
    return ref
        .watch(rbClientProvider)
        .resourceDetail(bookingTypeId, resourceId);
  },
);

final roomDayProvider = FutureProvider.autoDispose
    .family<List<Segment>, (String, String, LondonDay)>(
  (ref, key) async {
    final (bookingTypeId, resourceId, day) = key;
    final client = ref.watch(rbClientProvider);
    final pool = ref.watch(rbRequestPoolProvider);
    final data = await ref.watch(
      bookingTypeDataProvider(bookingTypeId).future,
    );
    final busy = await pool.run(
      () => client.busyTimes(
        bookingTypeId,
        resourceId,
        day.startInstant,
        day.endInstant,
      ),
    );
    return daySegments(
      busy: busy,
      grid: data.grid,
      day: day,
      now: DateTime.now(),
    );
  },
);

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>(
  (ref) async {
    final bookings = await ref.watch(rbClientProvider).myBookings();
    final now = DateTime.now();
    final upcoming = [
      for (final booking in bookings)
        if (booking.end.isAfter(now)) booking,
    ]..sort((a, b) => a.start.compareTo(b.start));
    return upcoming;
  },
);
