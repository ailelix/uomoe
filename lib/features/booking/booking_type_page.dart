import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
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

/// Sheet sizes (fraction of the body) on compact screens.
const double _sheetPeek = 0.44;
const double _sheetFull = 0.88;

/// Space the time pill takes at the top of the map.
const double _mapPillSpace = 50;

/// Space the colour legend takes at the bottom of the map.
const double _mapLegendSpace = 40;

/// Space the floating booking bar needs below the last timeline row.
const double _bookingBarSpace = 88;

/// Arrangement of the floor plan and the timeline when both are shown at
/// medium/expanded widths.
enum BookingPaneLayout { mapAboveTimeline, sideBySide }

/// Long, thin floors (Engineering A / MECD floor 1 is ~115 m × 37 m) need the
/// full width above the timeline in portrait. Landscape has enough horizontal
/// room to keep them side by side, even on a phone (issue: phone landscape).
@visibleForTesting
BookingPaneLayout bookingPaneLayoutFor({
  required Size floorSize,
  required Orientation orientation,
}) {
  final longFloor =
      floorSize.height > 0 && floorSize.width / floorSize.height > 2.5;
  return longFloor && orientation == Orientation.portrait
      ? BookingPaneLayout.mapAboveTimeline
      : BookingPaneLayout.sideBySide;
}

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

    final body = Column(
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
    );

    // While loading the content builds its own app bar; fall back to a plain
    // one so the page always has a back button.
    if (data.hasValue) return body;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navBooking)),
      body: body,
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
  final DraggableScrollableController _sheet = DraggableScrollableController();
  ScrollController? _sheetScroll;
  LondonDay? _day;
  TimeRange? _selection;
  String? _selectedResourceId;

  @override
  void dispose() {
    _timelineController.dispose();
    _sheet.dispose();
    super.dispose();
  }

  String get _bookingTypeId => widget.data.type.identity;
  TimeGrid get _grid => widget.data.grid;

  BookingSelectionNotifier get _remembered =>
      ref.read(bookingSelectionProvider(_bookingTypeId).notifier);

  List<LondonDay> _dateDays(
    CalendarOptions calendar,
    RbInstitutionSettings settings,
    DateTime now,
  ) {
    final days = <LondonDay>[];
    var cursor = LondonDay.of(now);
    for (var i = 0; i < 28; i++) {
      final weekday = cursor.weekday % 7;
      if (calendar.showWeekends || !settings.weekendDays.contains(weekday)) {
        days.add(cursor);
      }
      cursor = cursor.addDays(1);
    }
    return days;
  }

  /// First bookable hour of [day] (or the next one today).
  TimeRange _rangeFor(LondonDay day, DateTime now) {
    final initial = defaultSelection(_grid, now);
    if (initial.day == day) return initial.range;
    final slots = slotStarts(_grid, day);
    final dayEnd = _DayBounds(_grid, day).end;
    final start = slots.isEmpty ? _DayBounds(_grid, day).start : slots.first;
    final end = start.add(const Duration(hours: 1));
    return TimeRange(start: start, end: end.isAfter(dayEnd) ? dayEnd : end);
  }

  TimelineRow _row(
    RbResource resource,
    String? label,
    LondonDay day,
    Map<String, List<TimeRange>> mine,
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
      mine: mine[resource.identity] ?? const [],
    );
  }

  /// Scrolls just enough to show the row; leaves it alone when visible.
  void _revealResource(List<TimelineRow> rows, String resourceId) {
    final index = rows.indexWhere((r) => r.resource.identity == resourceId);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _sheetScroll ?? _timelineController;
      if (!controller.hasClients) return;
      final position = controller.position;
      final extent = timelineRowExtent(rows);
      final top = index * extent;
      final bottom = top + extent;
      final viewTop = position.pixels;
      // The floating booking bar covers the bottom of the list.
      final viewBottom =
          viewTop + position.viewportDimension - _bookingBarSpace;
      double? target;
      if (top < viewTop) {
        target = top;
      } else if (bottom > viewBottom) {
        target = bottom - (position.viewportDimension - _bookingBarSpace);
      }
      if (target == null) return;
      controller.animateTo(
        target.clamp(0.0, position.maxScrollExtent),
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
        ref
            .read(
              roomDayProvider((_bookingTypeId, row.resource.identity, day))
                  .future,
            )
            .then<void>((_) {}, onError: (_) {}),
    ]);
  }

  Future<void> _openConfirm(TimelineRow row, TimeRange selection) async {
    final created = await showBookingConfirm(
      context,
      type: widget.data.type,
      resource: row.resource,
      capacity: row.capacity,
      range: selection,
    );
    if (created == null || !mounted) return;
    ref.invalidate(myBookingsProvider);
    context.go('/booking/mine?highlight=$created');
  }

  void _selectLocation(int index) {
    _remembered.selectLocation(index);
    setState(() => _selectedResourceId = null);
  }

  void _selectFloor(int index) {
    _remembered.selectFloor(index);
    setState(() => _selectedResourceId = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.extension<BookingColors>() ?? BookingColors.light;
    final locations = widget.data.locations;
    final type = widget.data.type;
    final windowClass = windowClassFor(MediaQuery.sizeOf(context).width);
    final now = DateTime.now();

    if (locations.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(type.name)),
        body: EmptyState(
          icon: Icons.meeting_room_outlined,
          message: l10n.bookingNoResources,
        ),
      );
    }

    final settings =
        ref.watch(rbInstitutionSettingsProvider).asData?.value ??
        const RbInstitutionSettings();
    final dateDays = _dateDays(type.effectiveCalendar(settings), settings, now);

    // Day and selection: start from the default and drop a selection that
    // time has overtaken (the page may stay open for a while).
    var day = _day ?? defaultSelection(_grid, now).day;
    if (dateDays.isNotEmpty && !dateDays.contains(day)) day = dateDays.first;
    var selection = _selection;
    if (selection == null ||
        _day != day ||
        (day == LondonDay.of(now) && selection.start.isBefore(now))) {
      selection = _rangeFor(day, now);
    }
    _day = day;
    _selection = selection;

    final remembered = ref.watch(bookingSelectionProvider(_bookingTypeId));
    final locationIndex = remembered.locationIndex.clamp(
      0,
      locations.length - 1,
    );
    final location = locations[locationIndex];

    MappedFloor? mappedFloor;
    var floorIndex = 0;
    if (location is MapLocation) {
      floorIndex = (remembered.floorIndex ?? defaultFloorIndex(location)).clamp(
        0,
        location.floors.length - 1,
      );
      mappedFloor = location.floors[floorIndex];
    }

    final mine = ownBookingsByResource(
      ref.watch(myBookingsProvider).asData?.value ?? const [],
    );

    final rows = <TimelineRow>[
      if (mappedFloor != null)
        for (final room in mappedFloor.rooms)
          _row(room.resource, room.room.label, day, mine)
      else
        for (final resource in location.resources)
          _row(resource, null, day, mine),
    ];

    final selectedId =
        rows.any((r) => r.resource.identity == _selectedResourceId)
        ? _selectedResourceId
        : null;
    TimelineRow? selectedRow;
    for (final row in rows) {
      if (row.resource.identity == selectedId) selectedRow = row;
    }
    final selectedSegments = selectedRow?.segments.asData?.value;
    final selectedFree =
        selectedSegments != null &&
        isRangeFree(selectedSegments, selection) &&
        !selectedRow!.mine.any((r) => rangesOverlap(r, selection!));

    final roomStates = <String, RoomState>{
      for (final row in rows)
        row.resource.identity: row.mine.any((r) => rangesOverlap(r, selection!))
            ? RoomState.mine
            : switch (row.segments.asData?.value) {
                null =>
                  row.segments.hasError ? RoomState.busy : RoomState.loading,
                final segs =>
                  isRangeFree(segs, selection)
                      ? RoomState.free
                      : RoomState.busy,
              },
    };
    final freeCount = roomStates.values
        .where((s) => s == RoomState.free)
        .length;

    final onSheet = mappedFloor != null && windowClass == WindowClass.compact;
    final showBar = selectedRow != null && selectedFree;

    Widget timeline({ScrollController? controller}) => TimelineView(
      grid: _grid,
      day: day,
      now: now,
      rows: rows,
      selection: selection!,
      selectedResourceId: selectedId,
      controller: controller ?? _timelineController,
      bottomPadding: showBar ? _bookingBarSpace : 0,
      onSelectionChanged: (range) => setState(() => _selection = range),
      onRetry: (resourceId) =>
          ref.invalidate(roomDayProvider((_bookingTypeId, resourceId, day))),
      onRefresh: onSheet ? null : () => _refreshRows(rows, day),
      onRowTap: (resourceId, range) {
        setState(() {
          _selectedResourceId = resourceId;
          if (range != null) _selection = range;
        });
        _revealResource(rows, resourceId);
      },
    );

    Widget map(MapLocation location, MappedFloor floor, EdgeInsets obscured) {
      final resourceIdByRoom = <FloorPlanRoom, String>{
        for (final room in floor.rooms) room.room: room.resource.identity,
      };
      return Stack(
        children: [
          Positioned.fill(
            child: FloorPlanView(
              floor: floor.floor,
              stateByResourceId: roomStates,
              selectedResourceId: selectedId,
              resourceIdByRoom: resourceIdByRoom,
              obscured: obscured.copyWith(
                bottom: obscured.bottom + _mapLegendSpace,
              ),
              controlsPadding: EdgeInsets.only(
                right: 10,
                bottom: obscured.bottom + 4,
              ),
              onRoomTap: (resourceId) {
                setState(() => _selectedResourceId = resourceId);
                _revealResource(rows, resourceId);
              },
            ),
          ),
          Positioned(
            top: 10,
            left: 10,
            child: _MapPill(
              text:
                  '${_rangeText(selection!)} · '
                  '${l10n.bookingRoomFreeCount(freeCount, rows.length)}',
            ),
          ),
          Positioned(
            left: 10,
            bottom: obscured.bottom + 10,
            child: _MapLegend(
              items: [
                (colors.bookingFree, l10n.bookingLegendFree),
                (colors.bookingBusy, l10n.bookingLegendBusy),
                (colors.bookingMine, l10n.bookingLegendMine),
              ],
            ),
          ),
          if (location.floors.length > 1)
            Positioned(
              top: 10,
              right: 10,
              child: _FloorPicker(
                labels: [for (final f in location.floors) f.floor.label],
                selected: floorIndex,
                tooltip: l10n.bookingFloor,
                onSelected: _selectFloor,
              ),
            ),
        ],
      );
    }

    final dateStrip = _DateStrip(
      days: dateDays,
      selected: day,
      today: LondonDay.of(now),
      localeName: l10n.localeName,
      todayLabel: l10n.bookingToday,
      onSelected: (candidate) => setState(() {
        _day = candidate;
        _selection = _rangeFor(candidate, DateTime.now());
      }),
    );

    Widget content;
    if (location is MapLocation && mappedFloor != null) {
      final floor = mappedFloor;
      final floorButtons = location.floors.length > 1 ? 56.0 : 0.0;
      if (windowClass == WindowClass.compact) {
        content = LayoutBuilder(
          builder: (context, constraints) {
            final obscured = EdgeInsets.only(
              top: _mapPillSpace,
              right: floorButtons,
              bottom: constraints.maxHeight * _sheetPeek,
            );
            return Stack(
              children: [
                Positioned.fill(child: map(location, floor, obscured)),
                DraggableScrollableSheet(
                  controller: _sheet,
                  initialChildSize: _sheetPeek,
                  minChildSize: 0.2,
                  maxChildSize: _sheetFull,
                  snap: true,
                  snapSizes: const [_sheetPeek],
                  builder: (context, scrollController) {
                    _sheetScroll = scrollController;
                    return _SheetSurface(
                      sheet: _sheet,
                      peek: _sheetPeek,
                      full: _sheetFull,
                      child: timeline(controller: scrollController),
                    );
                  },
                ),
              ],
            );
          },
        );
      } else {
        _sheetScroll = null;
        final mapPane = map(
          location,
          floor,
          EdgeInsets.only(top: _mapPillSpace, right: floorButtons),
        );
        final size = floor.floor.size;
        final layout = bookingPaneLayoutFor(
          floorSize: size,
          orientation: MediaQuery.orientationOf(context),
        );
        content = layout == BookingPaneLayout.mapAboveTimeline
            ? Column(
                children: [
                  Expanded(flex: 9, child: mapPane),
                  Divider(height: 1, color: theme.colorScheme.outlineVariant),
                  Expanded(flex: 11, child: timeline()),
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 11, child: mapPane),
                  VerticalDivider(
                    width: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  Expanded(flex: 10, child: timeline()),
                ],
              );
      }
    } else {
      _sheetScroll = null;
      content = timeline();
    }

    Widget? bar;
    if (showBar) {
      final row = selectedRow;
      final dateText = DateFormat.MMMEd(l10n.localeName)
          .format(DateTime.utc(day.year, day.month, day.day));
      bar = _BookingBar(
        title: '${row.label ?? row.resource.name} · ${_rangeText(selection)}',
        subtitle: [
          if (row.label != null) row.resource.name,
          if (row.capacity != null) l10n.bookingCapacity(row.capacity!),
          dateText,
        ].join(' · '),
        action: l10n.bookingSubmit,
        onPressed: () => _openConfirm(row, selection!),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: _TitleBlock(
          typeName: type.name,
          locations: locations,
          selected: locationIndex,
          otherRoomsLabel: l10n.bookingOtherRooms,
          onSelected: _selectLocation,
        ),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => _refreshRows(rows, day),
          ),
          IconButton(
            tooltip: l10n.bookingMyBookings,
            icon: const Icon(Icons.event_note_outlined),
            onPressed: () => context.go('/booking/mine'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(_DateStrip.height),
          child: dateStrip,
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(child: content),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: bar ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Start and end instants of the bookable part of a day.
class _DayBounds {
  _DayBounds(TimeGrid grid, LondonDay day)
    : start = londonToInstant(
        day.year,
        day.month,
        day.day,
        grid.dayStartMinute ~/ 60,
        grid.dayStartMinute % 60,
      ),
      end = grid.dayEndMinute >= 1440
          ? day.addDays(1).startInstant
          : londonToInstant(
              day.year,
              day.month,
              day.day,
              grid.dayEndMinute ~/ 60,
              grid.dayEndMinute % 60,
            );

  final DateTime start;
  final DateTime end;
}

/// App bar title: the location (a menu when there is more than one) above the
/// Booking Type name.
class _TitleBlock extends StatelessWidget {
  const _TitleBlock({
    required this.typeName,
    required this.locations,
    required this.selected,
    required this.otherRoomsLabel,
    required this.onSelected,
  });

  final String typeName;
  final List<BookingLocation> locations;
  final int selected;
  final String otherRoomsLabel;
  final ValueChanged<int> onSelected;

  String _title(BookingLocation l) =>
      l.title.isEmpty ? otherRoomsLabel : l.title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (locations.length <= 1) {
      return Text(typeName, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return PopupMenuButton<int>(
      initialValue: selected,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 360),
      itemBuilder: (context) => [
        for (var i = 0; i < locations.length; i++)
          PopupMenuItem(
            value: i,
            child: Row(
              children: [
                Icon(
                  locations[i] is MapLocation
                      ? Icons.map_outlined
                      : Icons.view_list_outlined,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    _title(locations[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _title(locations[selected]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
            Text(
              typeName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateStrip extends StatefulWidget {
  const _DateStrip({
    required this.days,
    required this.selected,
    required this.today,
    required this.localeName,
    required this.todayLabel,
    required this.onSelected,
  });

  static const double height = 68;
  static const double _itemWidth = 48;
  static const double _gap = 6;

  final List<LondonDay> days;
  final LondonDay selected;
  final LondonDay today;
  final String localeName;
  final String todayLabel;
  final ValueChanged<LondonDay> onSelected;

  @override
  State<_DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<_DateStrip> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(_DateStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _reveal();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reveal() {
    final index = widget.days.indexOf(widget.selected);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      final p = _controller.position;
      const step = _DateStrip._itemWidth + _DateStrip._gap;
      final left = 12 + index * step;
      final right = left + _DateStrip._itemWidth;
      if (left >= p.pixels && right <= p.pixels + p.viewportDimension) return;
      _controller.animateTo(
        (left - p.viewportDimension / 2 + _DateStrip._itemWidth / 2).clamp(
          0.0,
          p.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final weekday = DateFormat.E(widget.localeName);
    final month = DateFormat.MMM(widget.localeName);

    return SizedBox(
      height: _DateStrip.height,
      child: ListView.separated(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
        itemCount: widget.days.length,
        separatorBuilder: (_, _) => const SizedBox(width: _DateStrip._gap),
        itemBuilder: (context, index) {
          final day = widget.days[index];
          final date = DateTime.utc(day.year, day.month, day.day);
          final selected = day == widget.selected;
          final isToday = day == widget.today;
          final newMonth =
              index == 0 || widget.days[index - 1].month != day.month;
          final top = isToday
              ? widget.todayLabel
              : (newMonth ? month.format(date) : weekday.format(date));
          final fg = selected ? scheme.onPrimary : scheme.onSurface;
          final fgMuted = selected
              ? scheme.onPrimary.withValues(alpha: 0.85)
              : (isToday || newMonth
                    ? scheme.primary
                    : scheme.onSurfaceVariant);

          return Semantics(
            button: true,
            selected: selected,
            label: DateFormat.MMMMEEEEd(widget.localeName).format(date),
            child: Material(
              color: selected ? scheme.primary : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: selected || !isToday
                    ? BorderSide.none
                    : BorderSide(color: scheme.primary),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onSelected(day),
                child: SizedBox(
                  width: _DateStrip._itemWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        top,
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: fgMuted,
                          fontWeight: isToday || newMonth
                              ? FontWeight.w600
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${day.day}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: fg,
                          fontWeight: selected ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Rounded surface of the compact timeline sheet; its handle drags the sheet.
class _SheetSurface extends StatelessWidget {
  const _SheetSurface({
    required this.sheet,
    required this.peek,
    required this.full,
    required this.child,
  });

  final DraggableScrollableController sheet;
  final double peek;
  final double full;
  final Widget child;

  void _toggle() {
    if (!sheet.isAttached) return;
    final target = sheet.size < (peek + full) / 2 ? full : peek;
    sheet.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 3,
      shadowColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            onVerticalDragUpdate: (d) {
              if (!sheet.isAttached) return;
              final height = context.size?.height ?? 1;
              final parent = height / sheet.size;
              sheet.jumpTo((sheet.size - d.delta.dy / parent).clamp(0.2, full));
            },
            onVerticalDragEnd: (d) {
              if (!sheet.isAttached) return;
              final v = d.primaryVelocity ?? 0;
              final target = v < -300
                  ? full
                  : v > 300
                  ? peek
                  : (sheet.size < (peek + full) / 2 ? peek : full);
              sheet.animateTo(
                target,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
              );
            },
            child: SizedBox(
              height: 18,
              width: double.infinity,
              child: Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _MapPill extends StatelessWidget {
  const _MapPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.94),
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(text, style: theme.textTheme.labelLarge),
      ),
    );
  }
}

/// What the room colours mean.
class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.items});

  final List<(Color, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.94),
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (color, label) in items)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: scheme.onSurface, width: 1),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Vertical floor buttons, top floor first.
class _FloorPicker extends StatelessWidget {
  const _FloorPicker({
    required this.labels,
    required this.selected,
    required this.tooltip,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final String tooltip;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              Tooltip(
                message: '$tooltip ${labels[i]}',
                child: Material(
                  color: i == selected ? scheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelected(i),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: Text(
                          labels[i],
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: i == selected
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BookingBar extends StatelessWidget {
  const _BookingBar({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Material(
        color: scheme.primary,
        elevation: 4,
        shadowColor: scheme.primary.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimary.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.onPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      action,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
