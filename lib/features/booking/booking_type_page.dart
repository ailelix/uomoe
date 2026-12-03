import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/async_value_view.dart';
import 'package:uomoe/shared/state_views.dart';
import 'package:uomoe/shared/window_size.dart';

import 'booking_confirm_sheet.dart';
import 'booking_locations.dart';
import 'booking_providers.dart';
import 'booking_time.dart';
import 'floor_plan/floor_plan.dart';
import 'floor_plan/floor_plan_view.dart';
import 'timeline_view.dart';

class BookingTypePage extends ConsumerWidget {
  const BookingTypePage({super.key, required this.bookingTypeId});

  final String bookingTypeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref
        .watch(rbSessionProvider)
        .whenOrNull(data: (state) => state);
    final data = ref.watch(bookingTypeDataProvider(bookingTypeId));

    return Scaffold(
      appBar: AppBar(
        title: Text(data.asData?.value.type.name ?? l10n.navBooking),
      ),
      body: Column(
        children: [
          if (session == SessionState.needsInteractiveLogin)
            NeedsLoginBanner(
              title: l10n.bookingNeedsLoginTitle,
              onSignIn: () => ref.read(rbAuthProvider).login(),
            ),
          Expanded(
            child: AsyncValueView<BookingTypeData>(
              value: data,
              onSignIn: () => ref.read(rbAuthProvider).login(),
              onRetry: () async {
                ref.invalidate(bookingTypeDataProvider(bookingTypeId));
              },
              data: (data) => _BookingTypeContent(data: data),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingTypeContent extends ConsumerStatefulWidget {
  const _BookingTypeContent({required this.data});

  final BookingTypeData data;

  @override
  ConsumerState<_BookingTypeContent> createState() =>
      _BookingTypeContentState();
}

class _BookingTypeContentState extends ConsumerState<_BookingTypeContent> {
  final ScrollController _timelineController = ScrollController();
  ScrollController? _sheetController;
  LondonDay? _day;
  TimeRange? _selection;
  String? _selectedResourceId;

  @override
  void dispose() {
    _timelineController.dispose();
    super.dispose();
  }

  String get _bookingTypeId => widget.data.type.identity;

  List<LondonDay> _dateDays(
    CalendarOptions calendar,
    RbInstitutionSettings settings,
  ) {
    final days = <LondonDay>[];
    var cursor = LondonDay.of(DateTime.now());
    for (var i = 0; i < 28; i++) {
      final weekday = cursor.weekday % 7;
      if (calendar.showWeekends || !settings.weekendDays.contains(weekday)) {
        days.add(cursor);
      }
      cursor = cursor.addDays(1);
    }
    return days;
  }

  TimeRange _firstRange(TimeGrid grid, LondonDay day) {
    final slots = slotStarts(grid, day);
    if (slots.isEmpty) {
      final start = londonToInstant(
        day.year,
        day.month,
        day.day,
        grid.dayStartMinute ~/ 60,
        grid.dayStartMinute % 60,
      );
      return TimeRange(start: start, end: start);
    }
    final start = slots.first;
    final dayEnd = grid.dayEndMinute >= 1440
        ? day.addDays(1).startInstant
        : londonToInstant(
            day.year,
            day.month,
            day.day,
            grid.dayEndMinute ~/ 60,
            grid.dayEndMinute % 60,
          );
    final end = start.add(const Duration(minutes: 60));
    return TimeRange(start: start, end: end.isAfter(dayEnd) ? dayEnd : end);
  }

  TimelineRow _row(
    RbResource resource,
    String? label,
    LondonDay day,
  ) {
    final capacity = ref
        .watch(resourceDetailProvider((_bookingTypeId, resource.identity)))
        .asData
        ?.value
        .capacity;
    final segments = ref.watch(
      roomDayProvider((_bookingTypeId, resource.identity, day)),
    );
    return TimelineRow(
      resource: resource,
      label: label,
      capacity: capacity,
      segments: segments,
    );
  }

  void _scrollToResource(List<TimelineRow> rows, String resourceId) {
    final index = rows.indexWhere(
      (row) => row.resource.identity == resourceId,
    );
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _sheetController ?? _timelineController;
      if (!controller.hasClients) return;
      final target = (index * kTimelineRowHeight).clamp(
        0.0,
        controller.position.maxScrollExtent,
      );
      controller.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _refreshRows(List<TimelineRow> rows, LondonDay day) async {
    for (final row in rows) {
      ref.invalidate(
        roomDayProvider((_bookingTypeId, row.resource.identity, day)),
      );
    }
    await Future.wait([
      for (final row in rows)
        () async {
          try {
            await ref.read(
              roomDayProvider((_bookingTypeId, row.resource.identity, day))
                  .future,
            );
          } catch (_) {
            // The row shows its own retry state.
          }
        }(),
    ]);
  }

  Future<void> _openConfirm(
    BuildContext context,
    TimelineRow row,
    TimeRange selection,
  ) async {
    final created = await showBookingConfirm(
      context,
      type: widget.data.type,
      resource: row.resource,
      capacity: row.capacity,
      range: selection,
    );
    if (created == null || !context.mounted) return;
    ref.invalidate(myBookingsProvider);
    context.go('/booking/mine?highlight=$created');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locations = widget.data.locations;
    final grid = widget.data.grid;
    final windowClass = windowClassFor(MediaQuery.sizeOf(context).width);
    final now = DateTime.now();

    if (locations.isEmpty) {
      return EmptyState(
        icon: Icons.meeting_room_outlined,
        message: l10n.bookingNoResources,
      );
    }

    final settings = ref
        .watch(rbInstitutionSettingsProvider)
        .asData
        ?.value ??
        const RbInstitutionSettings();
    final calendar = widget.data.type.effectiveCalendar(settings);
    final dateDays = _dateDays(calendar, settings);

    final remembered = ref.watch(bookingSelectionProvider(_bookingTypeId));
    final locationIndex = math.min(
      math.max(remembered.locationIndex, 0),
      locations.length - 1,
    );
    final location = locations[locationIndex];

    final initial = defaultSelection(grid, now);
    var day = _day ?? initial.day;
    if (!dateDays.contains(day) && dateDays.isNotEmpty) {
      day = dateDays.first;
    }
    final initialSelection = day == initial.day
        ? initial.range
        : _firstRange(grid, day);
    final selection = _selection ?? initialSelection;
    if (_day == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _day == null) {
          setState(() {
            _day = day;
            _selection = selection;
          });
        }
      });
    }

    FloorPlanFloor? floor;
    List<MappedRoom> mapRooms = const [];
    if (location is MapLocation) {
      final floorIndex = math.min(
        math.max(remembered.floorIndex, 0),
        location.floors.length - 1,
      );
      final mappedFloor = location.floors[floorIndex];
      floor = mappedFloor.floor;
      mapRooms = mappedFloor.rooms;
    }

    final rows = <TimelineRow>[
      if (location is MapLocation)
        for (final room in mapRooms)
          _row(room.resource, room.room.label, day)
      else
        for (final resource in location.resources) _row(resource, null, day),
    ];

    final selectedId = rows.any(
      (row) => row.resource.identity == _selectedResourceId,
    )
        ? _selectedResourceId
        : null;
    TimelineRow? selectedRow;
    for (final row in rows) {
      if (row.resource.identity == selectedId) selectedRow = row;
    }
    final selectedFree =
        selectedRow?.segments.asData?.value != null &&
        isRangeFree(selectedRow!.segments.asData!.value, selection);

    final roomStates = <String, RoomState>{};
    for (final row in rows) {
      final segments = row.segments.asData?.value;
      roomStates[row.resource.identity] = segments == null
          ? (row.segments.hasError ? RoomState.busy : RoomState.loading)
          : (isRangeFree(segments, selection)
                ? RoomState.free
                : RoomState.busy);
    }
    final freeCount = rows
        .where((row) => roomStates[row.resource.identity] == RoomState.free)
        .length;

    Widget timelinePane({ScrollController? controller}) {
      Widget? heading;
      if (location is ListLocation) {
        heading = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            location.title.isEmpty ? l10n.bookingOtherRooms : location.title,
            style: theme.textTheme.titleSmall,
          ),
        );
      }
      return Column(
        children: [
          ?heading,
          Expanded(
            child: TimelineView(
              grid: grid,
              day: day,
              now: now,
              rows: rows,
              selection: selection,
              selectedResourceId: selectedId,
              controller: controller ?? _timelineController,
              onSelectionChanged: (range) =>
                  setState(() => _selection = range),
              onRetry: (resourceId) => ref.invalidate(
                roomDayProvider((_bookingTypeId, resourceId, day)),
              ),
              onRefresh: () => _refreshRows(rows, day),
              onRowTap: (resourceId, range) {
                setState(() {
                  _selectedResourceId = resourceId;
                  if (range != null) _selection = range;
                });
                _scrollToResource(rows, resourceId);
              },
            ),
          ),
        ],
      );
    }

    Widget mapPane(FloorPlanFloor floor) {
      final resourceIdByRoom = <FloorPlanRoom, String>{
        for (final room in mapRooms)
          room.room: room.resource.identity,
      };
      return Stack(
        children: [
          Positioned.fill(
            child: FloorPlanView(
              floor: floor,
              stateByResourceId: roomStates,
              selectedResourceId: selectedId,
              resourceIdByRoom: resourceIdByRoom,
              onRoomTap: (resourceId) {
                setState(() => _selectedResourceId = resourceId);
                _scrollToResource(rows, resourceId);
              },
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: Card(
              elevation: 0,
              color: theme.colorScheme.surface.withValues(alpha: 0.92),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  '${_rangeText(selection)} · '
                  '${l10n.bookingRoomFreeCount(freeCount, rows.length)}',
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ),
          ),
          if (location is MapLocation)
            Positioned(
              top: 8,
              right: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < location.floors.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _FloorButton(
                        label: location.floors[i].floor.label,
                        selected: i == math.min(
                          math.max(remembered.floorIndex, 0),
                          location.floors.length - 1,
                        ),
                        onTap: () {
                          ref
                              .read(
                                bookingSelectionProvider(_bookingTypeId)
                                    .notifier,
                              )
                              .selectFloor(i);
                          setState(() => _selectedResourceId = null);
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    }

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (locations.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Icon(
                  Icons.place_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: locationIndex,
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < locations.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              locations[i].title.isEmpty
                                  ? l10n.bookingOtherRooms
                                  : locations[i].title,
                            ),
                          ),
                      ],
                      onChanged: (index) {
                        if (index == null) return;
                        ref
                            .read(
                              bookingSelectionProvider(_bookingTypeId)
                                  .notifier,
                            )
                            .selectLocation(index);
                        setState(() => _selectedResourceId = null);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(
          height: 66,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: dateDays.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final candidate = dateDays[index];
              final selected = candidate == day;
              final date = DateTime.utc(
                candidate.year,
                candidate.month,
                candidate.day,
              );
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final isToday = candidate == LondonDay.of(now);
                  setState(() {
                    _day = candidate;
                    _selection = isToday
                        ? defaultSelection(grid, DateTime.now()).range
                        : _firstRange(grid, candidate);
                  });
                },
                child: Container(
                  width: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        DateFormat.E(l10n.localeName).format(date),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: selected
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        '${candidate.day}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: selected
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurface,
                          fontWeight: selected ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );

    Widget? bookingBar;
    if (selectedRow != null && selectedFree) {
      final row = selectedRow;
      final dateText = DateFormat.yMMMd(l10n.localeName).format(
        DateTime.utc(day.year, day.month, day.day),
      );
      final details = [
        row.resource.name,
        if (row.capacity != null) l10n.bookingCapacity(row.capacity!),
        dateText,
      ].join(' · ');
      bookingBar = SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _openConfirm(context, row, selection),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${row.label ?? row.resource.name} · '
                      '${_rangeText(selection)}',
                    ),
                    Text(details, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget content;
    if (location is MapLocation && floor != null) {
      if (windowClass == WindowClass.compact) {
        content = Stack(
          children: [
            Positioned.fill(child: mapPane(floor)),
            Positioned.fill(
              child: DraggableScrollableSheet(
                initialChildSize: 0.42,
                minChildSize: 0.25,
                maxChildSize: 0.85,
                snap: true,
                snapSizes: const [0.42, 0.85],
                builder: (context, scrollController) => DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        blurRadius: 8,
                        color: Color(0x33000000),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 6),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            _sheetController = scrollController;
                            return timelinePane(controller: scrollController);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      } else {
        _sheetController = null;
        content = Row(
          children: [
            Expanded(child: mapPane(floor)),
            const VerticalDivider(width: 1),
            Expanded(child: timelinePane()),
          ],
        );
      }
    } else {
      _sheetController = null;
      content = timelinePane();
    }

    return Column(
      children: [
        controls,
        Expanded(child: content),
        ?bookingBar,
      ],
    );
  }
}

class _FloorButton extends StatelessWidget {
  const _FloorButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 42,
      height: 38,
      child: FilledButton(
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: selected
              ? colorScheme.primary
              : colorScheme.surfaceContainerHighest,
          foregroundColor: selected
              ? colorScheme.onPrimary
              : colorScheme.onSurfaceVariant,
        ),
        onPressed: onTap,
        child: Text(label),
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
