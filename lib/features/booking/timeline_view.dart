import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/shared/platform_refresh.dart';

import 'booking_time.dart';

/// Rows with a short map label (G04, 1A.007) put it in a narrow column on the
/// left; rooms known only by their long Resource Booker name get the name on
/// its own line above the bar instead.
const double _sideLabelWidth = 76;
const double _sideRowHeight = 44;
const double _stackedRowHeight = 62;
const double _trackInset = 12;
const double _checkWidth = 28;
const double _headerHeight = 44;

class TimelineRow {
  const TimelineRow({
    required this.resource,
    required this.capacity,
    required this.segments,
    this.label,
    this.mine = const [],
  });

  /// The student's own bookings of this room (drawn in the "mine" colour).
  final List<TimeRange> mine;

  final RbResource resource;
  final int? capacity;
  final AsyncValue<List<Segment>> segments;

  /// Short map label (G04, 1A.007) when available.
  final String? label;
}

/// Whether [rows] use the stacked layout (name above the bar).
bool timelineUsesStackedRows(List<TimelineRow> rows) =>
    rows.any((row) => row.label == null || row.label!.isEmpty);

/// Height of one row for [rows]; used to scroll a row into view.
double timelineRowExtent(List<TimelineRow> rows) =>
    timelineUsesStackedRows(rows) ? _stackedRowHeight : _sideRowHeight;

/// Height of the sticky header above the rows.
const double timelineHeaderHeight = _headerHeight + 1;

/// Maps instants of one booking day onto a horizontal track.
class _DayScale {
  _DayScale(this.grid, this.day)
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

  final TimeGrid grid;
  final LondonDay day;
  final DateTime start;
  final DateTime end;

  double fraction(DateTime instant) {
    final total = end.difference(start).inMicroseconds;
    if (total <= 0) return 0;
    return (instant.difference(start).inMicroseconds / total).clamp(0.0, 1.0);
  }

  double x(DateTime instant, double width) => fraction(instant) * width;

  DateTime instantAt(double dx, double width) {
    if (width <= 0) return start;
    final f = (dx / width).clamp(0.0, 1.0);
    return start.add(
      Duration(
        microseconds: (end.difference(start).inMicroseconds * f).round(),
      ),
    );
  }

  /// Whole London hours inside the day, for grid lines and labels.
  List<(int, DateTime)> hours() {
    final result = <(int, DateTime)>[];
    for (
      var h = (grid.dayStartMinute / 60).ceil();
      h * 60 < grid.dayEndMinute;
      h++
    ) {
      result.add((h, londonToInstant(day.year, day.month, day.day, h)));
    }
    return result;
  }
}

class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.grid,
    required this.day,
    required this.now,
    required this.rows,
    required this.selection,
    required this.selectedResourceId,
    required this.onSelectionChanged,
    required this.onRowTap,
    this.onRetry,
    this.onRefresh,
    this.controller,
    this.bottomPadding = 0,
  });

  final TimeGrid grid;
  final LondonDay day;
  final DateTime now;
  final List<TimelineRow> rows;
  final TimeRange selection;
  final String? selectedResourceId;
  final ValueChanged<TimeRange> onSelectionChanged;
  final void Function(String resourceId, TimeRange? range) onRowTap;
  final ValueChanged<String>? onRetry;

  /// Pull-to-refresh; leave null where the list drives a sheet.
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  /// Space kept free below the last row (e.g. for a floating button).
  final double bottomPadding;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

/// What a drag on the time axis does.
enum _DragMode {
  /// Draw a new range from the press point.
  create,

  /// Move only the start edge.
  start,

  /// Move only the end edge.
  end,

  /// Slide the whole range, keeping its length.
  move,
}

/// How close (in pixels) a press must be to an edge to grab it: a finger is
/// far less precise than a mouse pointer.
double _edgeSlopFor(PointerDeviceKind? kind) => switch (kind) {
  PointerDeviceKind.mouse || PointerDeviceKind.trackpad => 8,
  _ => 16,
};

class _TimelineViewState extends State<TimelineView> {
  _DragMode? _mode;
  TimeRange? _origin;
  DateTime? _pointerOrigin;

  _DayScale get _scale => _DayScale(widget.grid, widget.day);
  bool get _isToday => LondonDay.of(widget.now) == widget.day;

  /// Decides what a press at [pos] on a track of [width] grabs. The chip is
  /// only on the header; [allowCreate] is false on room rows so a stray
  /// horizontal swipe there cannot throw the selection away.
  _DragMode? _hit(
    Offset pos,
    double width, {
    required bool allowCreate,
    Rect? chip,
    PointerDeviceKind? kind,
  }) {
    if (chip != null && chip.inflate(2).contains(pos)) return _DragMode.move;
    final slop = _edgeSlopFor(kind);
    final left = _scale.x(widget.selection.start, width);
    final right = _scale.x(widget.selection.end, width);
    final toLeft = (pos.dx - left).abs();
    final toRight = (pos.dx - right).abs();
    if (toLeft <= slop || toRight <= slop) {
      return toLeft < toRight ? _DragMode.start : _DragMode.end;
    }
    if (pos.dx > left && pos.dx < right) return _DragMode.move;
    return allowCreate ? _DragMode.create : null;
  }

  /// Whether a new range may start at [instant] (not in a slot already
  /// begun, not after the bookable day).
  bool _creatable(DateTime instant) {
    if (!instant.isBefore(_scale.end)) return false;
    DateTime? slot;
    for (final s in slotStarts(widget.grid, widget.day)) {
      if (s.isAfter(instant)) break;
      slot = s;
    }
    return slot != null && !slot.isBefore(widget.now);
  }

  bool _dragStart(
    Offset pos,
    double width, {
    required bool allowCreate,
    Rect? chip,
    PointerDeviceKind? kind,
  }) {
    final mode = _hit(
      pos,
      width,
      allowCreate: allowCreate,
      chip: chip,
      kind: kind,
    );
    final instant = _scale.instantAt(pos.dx, width);
    if (mode == null) return false;
    if (mode == _DragMode.create && !_creatable(instant)) return false;
    setState(() => _mode = mode);
    _origin = widget.selection;
    _pointerOrigin = instant;
    if (mode == _DragMode.create) {
      widget.onSelectionChanged(
        dragRange(widget.grid, widget.day, instant, instant),
      );
    }
    return true;
  }

  void _dragUpdate(Offset pos, double width) {
    final mode = _mode;
    final origin = _origin;
    final pointerOrigin = _pointerOrigin;
    if (mode == null || origin == null || pointerOrigin == null) return;
    final instant = _scale.instantAt(pos.dx, width);
    final grid = widget.grid;
    final day = widget.day;
    final now = widget.now;
    final TimeRange next;
    switch (mode) {
      case _DragMode.create:
        final range = dragRange(
          grid,
          day,
          pointerOrigin,
          instant.isBefore(now) ? now : instant,
        );
        if (range.start.isBefore(now)) return;
        next = range;
      case _DragMode.start:
        next = resizeRangeStart(grid, day, origin, instant, now: now);
      case _DragMode.end:
        next = resizeRangeEnd(grid, day, origin, instant, now: now);
      case _DragMode.move:
        next = shiftRange(
          grid,
          day,
          origin,
          instant.difference(pointerOrigin),
          now: now,
        );
    }
    if (next.start != widget.selection.start ||
        next.end != widget.selection.end) {
      widget.onSelectionChanged(next);
    }
  }

  void _dragEnd() {
    if (_mode == null) return;
    setState(() => _mode = null);
    _origin = null;
    _pointerOrigin = null;
  }

  MouseCursor _cursorFor(
    Offset pos,
    double width, {
    required bool allowCreate,
    Rect? chip,
  }) {
    final mode =
        _mode ??
        _hit(
          pos,
          width,
          allowCreate: allowCreate,
          chip: chip,
          kind: PointerDeviceKind.mouse,
        );
    return switch (mode) {
      _DragMode.start || _DragMode.end => SystemMouseCursors.resizeColumn,
      _DragMode.move =>
        _mode == _DragMode.move
            ? SystemMouseCursors.grabbing
            : (allowCreate ? SystemMouseCursors.grab : MouseCursor.defer),
      _DragMode.create => SystemMouseCursors.precise,
      null => MouseCursor.defer,
    };
  }

  /// A tap on an empty part of the axis moves the range there, keeping its
  /// length; taps on the range itself do nothing.
  void _tapAxis(Offset pos, double width, Rect chip) {
    if (_hit(pos, width, allowCreate: true, chip: chip) != _DragMode.create) {
      return;
    }
    final instant = _scale.instantAt(pos.dx, width);
    if (!_creatable(instant)) return;
    final slot = dragRange(widget.grid, widget.day, instant, instant).start;
    widget.onSelectionChanged(
      shiftRange(
        widget.grid,
        widget.day,
        widget.selection,
        slot.difference(widget.selection.start),
        now: widget.now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.extension<BookingColors>() ?? BookingColors.light;
    final scale = _scale;
    final isToday = _isToday;
    final rows = widget.rows;
    final stacked = timelineUsesStackedRows(rows);
    final leftInset = stacked ? _trackInset : _sideLabelWidth;
    final rightInset = stacked ? _trackInset : _checkWidth;
    final bandDrag = _BandDrag(
      start: (pos, width, kind) =>
          _dragStart(pos, width, allowCreate: false, kind: kind),
      update: _dragUpdate,
      end: _dragEnd,
      cursor: (pos, width) => _cursorFor(pos, width, allowCreate: false),
    );

    Widget list;
    if (rows.isEmpty) {
      list = ListView(
        controller: widget.controller,
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.bookingNoResources,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    } else {
      list = ListView.builder(
        controller: widget.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: widget.bottomPadding),
        itemExtent: stacked ? _stackedRowHeight : _sideRowHeight,
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          final segments = row.segments.asData?.value;
          return _TimelineRowWidget(
            row: row,
            stacked: stacked,
            scale: scale,
            now: widget.now,
            isToday: isToday,
            selection: widget.selection,
            selected: row.resource.identity == widget.selectedResourceId,
            free:
                segments != null &&
                isRangeFree(segments, widget.selection) &&
                !row.mine.any((r) => rangesOverlap(r, widget.selection)),
            colors: colors,
            onRetry: widget.onRetry,
            bandDrag: bandDrag,
            onTap: (instant) => _handleRowTap(row, instant),
          );
        },
      );
      if (widget.onRefresh != null) {
        list = PlatformRefresh(onRefresh: widget.onRefresh!, child: list);
      }
    }

    final chipStyle = _chipTextStyle(theme);
    final textScaler = MediaQuery.textScalerOf(context);

    return Column(
      children: [
        SizedBox(
          height: _headerHeight,
          child: Padding(
            padding: EdgeInsets.only(left: leftInset, right: rightInset),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final chip = _chipRect(
                  _chipPainter(widget.selection, chipStyle, textScaler),
                  scale.x(widget.selection.start, width),
                  scale.x(widget.selection.end, width),
                  width,
                );
                return _HoverCursor(
                  cursor: (pos) =>
                      _cursorFor(pos, width, allowCreate: true, chip: chip),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onTapUp: (d) => _tapAxis(d.localPosition, width, chip),
                    onHorizontalDragStart: (d) => _dragStart(
                      d.localPosition,
                      width,
                      allowCreate: true,
                      chip: chip,
                      kind: d.kind,
                    ),
                    onHorizontalDragUpdate: (d) =>
                        _dragUpdate(d.localPosition, width),
                    onHorizontalDragEnd: (_) => _dragEnd(),
                    onHorizontalDragCancel: _dragEnd,
                    child: CustomPaint(
                      size: Size(width, constraints.maxHeight),
                      painter: _HeaderPainter(
                        scale: scale,
                        now: widget.now,
                        isToday: isToday,
                        selection: widget.selection,
                        colorScheme: theme.colorScheme,
                        colors: colors,
                        textStyle:
                            theme.textTheme.labelSmall ?? const TextStyle(),
                        chipStyle: chipStyle,
                        textScaler: textScaler,
                        active: _mode,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Divider(height: 1, color: theme.colorScheme.outlineVariant),
        Expanded(child: list),
      ],
    );
  }

  void _handleRowTap(TimelineRow row, DateTime? instant) {
    final segments = row.segments.asData?.value;
    if (instant == null || segments == null) {
      widget.onRowTap(row.resource.identity, null);
      return;
    }
    final inFree = segments.any(
      (s) =>
          s.kind == SegmentKind.free &&
          !instant.isBefore(s.start) &&
          instant.isBefore(s.end),
    );
    if (!inFree) {
      widget.onRowTap(row.resource.identity, null);
      return;
    }
    // Snap to the slot the tap falls in, but never before the free segment
    // (the first slot of a gap may start mid-segment for odd grids).
    DateTime? slotStart;
    for (final slot in slotStarts(widget.grid, widget.day)) {
      if (slot.isAfter(instant)) break;
      slotStart = slot;
    }
    if (slotStart == null || slotStart.isBefore(widget.now)) {
      widget.onRowTap(row.resource.identity, null);
      return;
    }
    final range = gapSelection(segments, slotStart, widget.selection.length);
    widget.onRowTap(
      row.resource.identity,
      range.length > Duration.zero ? range : null,
    );
  }
}

/// Drag callbacks the rows use to edit the selection band running through
/// them (edges and body only).
class _BandDrag {
  const _BandDrag({
    required this.start,
    required this.update,
    required this.end,
    required this.cursor,
  });

  final bool Function(Offset pos, double width, PointerDeviceKind? kind) start;
  final void Function(Offset pos, double width) update;
  final VoidCallback end;
  final MouseCursor Function(Offset pos, double width) cursor;
}

/// Shows the cursor [cursor] picks for the hovered position.
class _HoverCursor extends StatefulWidget {
  const _HoverCursor({required this.cursor, required this.child});

  final MouseCursor Function(Offset local) cursor;
  final Widget child;

  @override
  State<_HoverCursor> createState() => _HoverCursorState();
}

class _HoverCursorState extends State<_HoverCursor> {
  MouseCursor _cursor = MouseCursor.defer;

  void _update(Offset local) {
    final next = widget.cursor(local);
    if (next != _cursor) setState(() => _cursor = next);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: _cursor,
      onHover: (e) => _update(e.localPosition),
      onExit: (_) => setState(() => _cursor = MouseCursor.defer),
      child: Listener(
        // Keep the cursor right while dragging (no hover events then).
        onPointerMove: (e) => _update(e.localPosition),
        child: widget.child,
      ),
    );
  }
}

TextStyle _chipTextStyle(ThemeData theme) =>
    (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: theme.colorScheme.onPrimary,
      fontWeight: FontWeight.w600,
    );

TextPainter _chipPainter(
  TimeRange selection,
  TextStyle style,
  TextScaler textScaler,
) => TextPainter(
  text: TextSpan(
    text: '${_clock(selection.start)}–${_clock(selection.end)}',
    style: style,
  ),
  textDirection: TextDirection.ltr,
  textScaler: textScaler,
  maxLines: 1,
)..layout();

/// Where the time chip sits above the selection band; shared by painting and
/// hit-testing so the grab area matches what is drawn.
Rect _chipRect(TextPainter text, double left, double right, double width) {
  final chipW = text.width + 14;
  final chipH = text.height + 4;
  final x = ((left + right) / 2 - chipW / 2)
      .clamp(0.0, math.max(0.0, width - chipW))
      .toDouble();
  return Rect.fromLTWH(x, 2, chipW, chipH);
}

String _clock(DateTime instant) {
  final wall = toLondonWallClock(instant);
  return '${wall.hour.toString().padLeft(2, '0')}:'
      '${wall.minute.toString().padLeft(2, '0')}';
}

class _TimelineRowWidget extends StatelessWidget {
  const _TimelineRowWidget({
    required this.row,
    required this.stacked,
    required this.scale,
    required this.now,
    required this.isToday,
    required this.selection,
    required this.selected,
    required this.free,
    required this.colors,
    required this.onRetry,
    required this.bandDrag,
    required this.onTap,
  });

  final _BandDrag bandDrag;
  final TimelineRow row;
  final bool stacked;
  final _DayScale scale;
  final DateTime now;
  final bool isToday;
  final TimeRange selection;
  final bool selected;
  final bool free;
  final BookingColors colors;
  final ValueChanged<String>? onRetry;

  /// Called with the tapped instant on the bar, or null for the label.
  final ValueChanged<DateTime?> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final segments = row.segments;
    final capacity = row.capacity == null
        ? null
        : l10n.bookingCapacity(row.capacity!);

    Widget track;
    if (segments.hasError && !segments.hasValue) {
      track = Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: colorScheme.error,
          ),
          onPressed: onRetry == null
              ? null
              : () => onRetry!(row.resource.identity),
          icon: const Icon(Icons.refresh, size: 16),
          label: Text('${l10n.bookingLoadFailed} · ${l10n.retry}'),
        ),
      );
    } else {
      track = LayoutBuilder(
        builder: (context, constraints) => _HoverCursor(
          cursor: (pos) => bandDrag.cursor(pos, constraints.maxWidth),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) => onTap(
              scale.instantAt(d.localPosition.dx, constraints.maxWidth),
            ),
            onHorizontalDragStart: (d) =>
                bandDrag.start(d.localPosition, constraints.maxWidth, d.kind),
            onHorizontalDragUpdate: (d) =>
                bandDrag.update(d.localPosition, constraints.maxWidth),
            onHorizontalDragEnd: (_) => bandDrag.end(),
            onHorizontalDragCancel: bandDrag.end,
            child: CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _RowPainter(
                scale: scale,
                now: now,
                isToday: isToday,
                segments: segments.asData?.value,
                mine: row.mine,
                selection: selection,
                colors: colors,
                colorScheme: colorScheme,
              ),
            ),
          ),
        ),
      );
    }

    final check = free
        ? Icon(Icons.check_circle, size: 18, color: colors.bookingFree)
        : const SizedBox(width: 18);

    Widget content;
    if (stacked) {
      content = Padding(
        padding: const EdgeInsets.fromLTRB(_trackInset, 8, _trackInset, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(null),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row.resource.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: selected ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                  if (capacity != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      capacity,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  check,
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(child: track),
          ],
        ),
      );
    } else {
      content = Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(null),
            child: SizedBox(
              width: _sideLabelWidth,
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: selected ? FontWeight.w700 : null,
                      ),
                    ),
                    if (capacity != null)
                      Text(
                        capacity,
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: track),
          SizedBox(
            width: _checkWidth,
            child: Center(child: check),
          ),
        ],
      );
    }

    return Semantics(
      selected: selected,
      label: row.resource.name,
      child: ColoredBox(
        color: selected
            ? colorScheme.secondaryContainer.withValues(alpha: 0.55)
            : Colors.transparent,
        child: content,
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  _HeaderPainter({
    required this.scale,
    required this.now,
    required this.isToday,
    required this.selection,
    required this.colorScheme,
    required this.colors,
    required this.textStyle,
    required this.chipStyle,
    required this.textScaler,
    required this.active,
  });

  final _DayScale scale;
  final DateTime now;
  final bool isToday;
  final TimeRange selection;
  final ColorScheme colorScheme;
  final BookingColors colors;
  final TextStyle textStyle;
  final TextStyle chipStyle;
  final TextScaler textScaler;

  /// The part being dragged, drawn emphasised.
  final _DragMode? active;

  TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final baseline = size.height - 4;

    // Hour ticks; label every hour when there is room, otherwise every other.
    final hours = scale.hours();
    final probe = _text('00', textStyle);
    final perHour = hours.length < 2
        ? w
        : scale.x(hours[1].$2, w) - scale.x(hours[0].$2, w);
    final step = perHour >= probe.width * 1.8 ? 1 : 2;
    final tick = Paint()
      ..color = colorScheme.outlineVariant
      ..strokeWidth = 1;
    for (final (hour, instant) in hours) {
      final x = scale.x(instant, w);
      final major = hour % step == 0;
      canvas.drawLine(
        Offset(x, baseline - (major ? 6 : 3)),
        Offset(x, baseline),
        tick,
      );
      if (!major) continue;
      final past = isToday && instant.isBefore(now);
      final label = _text(
        hour.toString().padLeft(2, '0'),
        textStyle.copyWith(
          color: past
              ? colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
              : colorScheme.onSurfaceVariant,
        ),
      );
      final lx = (x - label.width / 2).clamp(0.0, w - label.width);
      label.paint(canvas, Offset(lx, baseline - 7 - label.height));
    }

    // Selection band with its time on a chip at the top and a grip on each
    // edge (both edges and the chip can be dragged).
    final left = scale.x(selection.start, w);
    final right = scale.x(selection.end, w);
    if (right > left) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          size.height - 12,
          right,
          size.height,
          const Radius.circular(3),
        ),
        Paint()
          ..color = colorScheme.primary.withValues(
            alpha: active == _DragMode.move ? 0.3 : 0.18,
          ),
      );
      final chipText = _chipPainter(selection, chipStyle, textScaler);
      final chip = _chipRect(chipText, left, right, w);
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, Radius.circular(chip.height / 2)),
        Paint()..color = colorScheme.primary,
      );
      chipText.paint(canvas, chip.topLeft + const Offset(7, 2));

      for (final (x, mode) in [
        (left, _DragMode.start),
        (right, _DragMode.end),
      ]) {
        final grip = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, size.height - 7),
            width: active == mode ? 6 : 4,
            height: 16,
          ),
          const Radius.circular(3),
        );
        canvas.drawRRect(
          grip.inflate(1.5),
          Paint()..color = colorScheme.surface,
        );
        canvas.drawRRect(grip, Paint()..color = colorScheme.primary);
      }
    }

    if (isToday && !now.isBefore(scale.start) && now.isBefore(scale.end)) {
      final x = scale.x(now, w);
      final path = Path()
        ..moveTo(x - 4, size.height - 6)
        ..lineTo(x + 4, size.height - 6)
        ..lineTo(x, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = colors.bookingNow);
    }
  }

  @override
  bool shouldRepaint(_HeaderPainter old) =>
      old.selection.start != selection.start ||
      old.selection.end != selection.end ||
      old.now != now ||
      old.isToday != isToday ||
      old.scale.start != scale.start ||
      old.scale.end != scale.end ||
      old.colorScheme != colorScheme ||
      old.colors != colors ||
      old.textStyle != textStyle ||
      old.chipStyle != chipStyle ||
      old.active != active ||
      old.textScaler != textScaler;
}

class _RowPainter extends CustomPainter {
  _RowPainter({
    required this.scale,
    required this.now,
    required this.isToday,
    required this.segments,
    required this.mine,
    required this.selection,
    required this.colors,
    required this.colorScheme,
  });

  final List<TimeRange> mine;
  final _DayScale scale;
  final DateTime now;
  final bool isToday;

  /// Null while loading: a placeholder bar is drawn.
  final List<Segment>? segments;
  final TimeRange selection;
  final BookingColors colors;
  final ColorScheme colorScheme;

  static const double _barInset = 7;
  static const double _gap = 1.5;
  static const Radius _radius = Radius.circular(4);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final top = math.min(_barInset, size.height / 4);
    final bottom = size.height - top;

    // Faint hour grid behind everything.
    final grid = Paint()
      ..color = colorScheme.outlineVariant.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (final (_, instant) in scale.hours()) {
      final x = scale.x(instant, w);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }

    final segs = segments;
    if (segs == null) {
      canvas.drawRRect(
        RRect.fromLTRBR(0, top, w, bottom, _radius),
        Paint()..color = colorScheme.surfaceContainerHighest,
      );
    } else {
      for (final segment in segs) {
        final left = scale.x(segment.start, w) + _gap / 2;
        final right = scale.x(segment.end, w) - _gap / 2;
        if (right - left < 0.5) continue;
        final rect = RRect.fromLTRBR(left, top, right, bottom, _radius);
        switch (segment.kind) {
          case SegmentKind.free:
            canvas.drawRRect(
              rect,
              Paint()
                ..color = colors.bookingFree.withValues(
                  alpha: colorScheme.brightness == Brightness.dark ? 0.42 : 0.3,
                ),
            );
          case SegmentKind.booked:
            canvas.drawRRect(
              rect,
              Paint()..color = colors.bookingBusy.withValues(alpha: 0.75),
            );
          case SegmentKind.closed:
            canvas.drawRRect(rect, Paint()..color = colors.bookingClosed);
            _hatch(canvas, rect);
          case SegmentKind.past:
            canvas.drawRRect(
              rect,
              Paint()..color = colorScheme.surfaceContainerHigh,
            );
        }
      }
    }

    // The student's own bookings sit on top of the server's "booked" blocks.
    for (final range in mine) {
      if (!range.end.isAfter(scale.start) || !range.start.isBefore(scale.end)) {
        continue;
      }
      final left = scale.x(range.start, w) + _gap / 2;
      final right = scale.x(range.end, w) - _gap / 2;
      if (right - left < 0.5) continue;
      canvas.drawRRect(
        RRect.fromLTRBR(left, top, right, bottom, _radius),
        Paint()..color = colors.bookingMine,
      );
    }

    // Selection band: continuous across rows, outlined at both ends.
    final left = scale.x(selection.start, w);
    final right = scale.x(selection.end, w);
    if (right > left) {
      canvas.drawRect(
        Rect.fromLTRB(left, 0, right, size.height),
        Paint()..color = colorScheme.primary.withValues(alpha: 0.12),
      );
      final edge = Paint()
        ..color = colorScheme.primary
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(left, 0), Offset(left, size.height), edge);
      canvas.drawLine(Offset(right, 0), Offset(right, size.height), edge);
    }

    if (isToday && !now.isBefore(scale.start) && now.isBefore(scale.end)) {
      final x = scale.x(now, w);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = colors.bookingNow
          ..strokeWidth = 1.5,
      );
    }
  }

  void _hatch(Canvas canvas, RRect rect) {
    canvas.save();
    canvas.clipRRect(rect);
    final paint = Paint()
      ..color = colorScheme.outlineVariant
      ..strokeWidth = 1;
    final h = rect.height;
    for (var x = rect.left - h; x < rect.right; x += 6) {
      canvas.drawLine(Offset(x, rect.bottom), Offset(x + h, rect.top), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RowPainter old) =>
      !identical(old.segments, segments) ||
      !identical(old.mine, mine) ||
      old.selection.start != selection.start ||
      old.selection.end != selection.end ||
      old.now != now ||
      old.isToday != isToday ||
      old.scale.start != scale.start ||
      old.scale.end != scale.end ||
      old.colors != colors ||
      old.colorScheme != colorScheme;
}
