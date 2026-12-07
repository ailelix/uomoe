import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'booking_locations.dart';
import 'booking_time.dart';
import 'floor_plan/floor_plan.dart';
import 'request_pool.dart';
import 'room_capacity_cache.dart';

final rbRequestPoolProvider = Provider<RequestPool>((ref) => RequestPool());

final bookingTypesProvider = FutureProvider<List<BookingType>>(
  (ref) => ref.watch(rbClientProvider).bookingTypes(),
);

final rbInstitutionSettingsProvider = FutureProvider<RbInstitutionSettings>(
  (ref) => ref.watch(rbClientProvider).institutionSettings(),
);

final floorPlansProvider = FutureProvider<List<FloorPlanBuilding>>(
  (ref) => loadFloorPlans(rootBundle),
);

class BookingSelection {
  const BookingSelection({this.locationIndex = 0, this.floorIndex});

  final int locationIndex;

  /// Null until the student picks a floor: the page then opens the
  /// building's default floor (see `defaultFloorIndex`).
  final int? floorIndex;

  @override
  bool operator ==(Object other) =>
      other is BookingSelection &&
      other.locationIndex == locationIndex &&
      other.floorIndex == floorIndex;

  @override
  int get hashCode => Object.hash(locationIndex, floorIndex);
}

/// Remembers the chosen location and floor per Booking Type for the session.
class BookingSelectionNotifier extends Notifier<BookingSelection> {
  BookingSelectionNotifier(this.bookingTypeId);

  final String bookingTypeId;

  @override
  BookingSelection build() => const BookingSelection();

  void selectLocation(int index) {
    state = BookingSelection(locationIndex: index);
  }

  void selectFloor(int index) {
    state = BookingSelection(
      locationIndex: state.locationIndex,
      floorIndex: index,
    );
  }
}

final bookingSelectionProvider =
    NotifierProvider.family<BookingSelectionNotifier, BookingSelection, String>(
      BookingSelectionNotifier.new,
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

final bookingTypeDataProvider = FutureProvider.autoDispose
    .family<BookingTypeData, String>((ref, bookingTypeId) async {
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
      final groups = await pool.run(() => client.resourceGroups(bookingTypeId));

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
    });

final roomCapacityCacheProvider = Provider<RoomCapacityCache>(
  (ref) => RoomCapacityCache(ref.watch(sharedPreferencesProvider)),
);

/// Capacity of a room, or null when it has none listed. Kept on disk (see
/// [RoomCapacityCache]); a miss costs one background-priority request so busy
/// times, which the timeline actually needs, go first.
final roomCapacityProvider = FutureProvider.family<int?, (String, String)>((
  ref,
  key,
) async {
  final (bookingTypeId, resourceId) = key;
  final cache = ref.watch(roomCapacityCacheProvider);
  final cached = cache.read(resourceId);
  if (cached != null) return cached.capacity;

  final client = ref.watch(rbClientProvider);
  final detail = await ref
      .watch(rbRequestPoolProvider)
      .run(
        () => client.resourceDetail(bookingTypeId, resourceId),
        priority: RequestPriority.background,
        retryIf: _isTimeoutLike,
      );
  await cache.write(resourceId, detail.capacity);
  return detail.capacity;
});

/// Per-room requests time out as [OfflineException]; one more try at the
/// back of the queue usually lands on a server that answers.
bool _isTimeoutLike(Object error) => error is OfflineException;

final roomDayProvider = FutureProvider.autoDispose
    .family<List<Segment>, (String, String, LondonDay)>((ref, key) async {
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
        retryIf: _isTimeoutLike,
      );
      return daySegments(
        busy: busy,
        grid: data.grid,
        day: day,
        now: DateTime.now(),
      );
    });

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>((
  ref,
) async {
  final bookings = await ref.watch(rbClientProvider).myBookings();
  final now = DateTime.now();
  final upcoming = [
    for (final booking in bookings)
      if (booking.end.isAfter(now)) booking,
  ]..sort((a, b) => a.start.compareTo(b.start));
  return upcoming;
});
