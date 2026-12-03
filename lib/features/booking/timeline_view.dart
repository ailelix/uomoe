import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'booking_time.dart';

const double _labelWidth = 112;
const double _checkWidth = 28;
const double kTimelineRowHeight = 44;

class TimelineRow {
  const TimelineRow({
    required this.resource,
    required this.capacity,
    required this.segments,
    this.label,
  });

  final RbResource resource;
  final int? capacity;
  final AsyncValue<List<Segment>> segments;

  /// Short map label (G04, 1A.007) when available.
  final String? label;
}

class TimelineView extends StatelessWidget {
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
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  DateTime get _dayStart => londonToInstant(
        day.year,
        day.month,
        day.day,
        grid.dayStartMinute ~/ 60,
        grid.dayStartMinute % 60,
      );

  DateTime get _dayEnd {
    if (grid.dayEndMinute >= 1440) return day.addDays(1).startInstant;
    return londonToInstant(
      day.year,
      day.month,
      day.day,
      grid.dayEndMinute ~/ 60,
      grid.dayEndMinute % 60,
    );
  }

  DateTime _instantAt(double dx, double width) {
    if (width <= 0) return _dayStart;
    final fraction = (dx / width).clamp(0.0, 1.0);
    final total = _dayEnd.difference(_dayStart);
    return _dayStart.add(
      Duration(microseconds: (total.inMicroseconds * fraction).round()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.extension<BookingColors>() ?? BookingColors.light;
    final isToday = LondonDay.of(now) == day;
    final freeFlags = {
      for (final row in rows)
        row.resource.identity:
            row.segments.asData?.value != null &&
            isRangeFree(row.segments.asData!.value, selection),
    };

    final list = ListView.builder(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      itemExtent: kTimelineRowHeight,
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        return _TimelineRowWidget(
          row: row,
          grid: grid,
          day: day,
          now: now,
          selection: selection,
          selected: row.resource.identity == selectedResourceId,
          free: freeFlags[row.resource.identity]!,
          isToday: isToday,
          colors: colors,
          onRetry: onRetry,
          onTap: (tapInstant, freeSegment) {
            if (!freeSegment) {
              onRowTap(row.resource.identity, null);
              return;
            }
            final slots = slotStarts(grid, day);
            var slotStart = slots.isNotEmpty ? slots.first : tapInstant;
            for (final slot in slots) {
              if (!slot.isAfter(tapInstant)) {
                slotStart = slot;
              } else {
                break;
              }
            }
            onRowTap(
              row.resource.identity,
              gapSelection(
                row.segments.asData?.value ?? const [],
                slotStart,
                selection.length,
              ),
            );
          },
        );
      },
    );

    return Column(
      children: [
        Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              const SizedBox(width: _labelWidth),
              Expanded(
                child: Text(
                  '${_clock(selection.start)}–${_clock(selection.end)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: _checkWidth),
            ],
          ),
        ),
        SizedBox(
          height: 30,
          child: Row(
            children: [
              const SizedBox(width: _labelWidth),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    var dragging = false;
                    DateTime? anchor;
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (details) {
                          final instant =
                              _instantAt(details.localPosition.dx, width);
                          if (instant.isBefore(now) ||
                              !instant.isBefore(_dayEnd)) {
                            return;
                          }
                          dragging = true;
                          anchor = instant;
                          onSelectionChanged(
                            dragRange(grid, day, anchor!, instant),
                          );
                        },
                        onPanUpdate: (details) {
                          if (!dragging) return;
                          final instant =
                              _instantAt(details.localPosition.dx, width);
                          onSelectionChanged(
                            dragRange(grid, day, anchor!, instant),
                          );
                        },
                        onPanEnd: (_) => dragging = false,
                        child: CustomPaint(
                          painter: _HeaderPainter(
                            grid: grid,
                            day: day,
                            now: now,
                            isToday: isToday,
                            selection: selection,
                            colorScheme: theme.colorScheme,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: _checkWidth),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: onRefresh == null
              ? list
              : RefreshIndicator(
                  onRefresh: onRefresh!,
                  child: list,
                ),
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.bookingNoResources,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

String _clock(DateTime instant) {
  final wall = toLondonWallClock(instant);
  return '${wall.hour.toString().padLeft(2, '0')}:'
      '${wall.minute.toString().padLeft(2, '0')}';
}

class _TimelineRowWidget extends StatelessWidget {
  const _TimelineRowWidget({
    required this.row,
    required this.grid,
    required this.day,
    required this.now,
    required this.selection,
    required this.selected,
    required this.free,
    required this.isToday,
    required this.colors,
    required this.onRetry,
    required this.onTap,
  });

  final TimelineRow row;
  final TimeGrid grid;
  final LondonDay day;
  final DateTime now;
  final TimeRange selection;
  final bool selected;
  final bool free;
  final bool isToday;
  final BookingColors colors;
  final ValueChanged<String>? onRetry;
  final void Function(DateTime instant, bool freeSegment) onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final segments = row.segments;
    final name = row.label ?? row.resource.name;

    Widget timeline;
    if (segments.hasValue) {
      timeline = LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final start = londonToInstant(
                day.year,
                day.month,
                day.day,
                grid.dayStartMinute ~/ 60,
                grid.dayStartMinute % 60,
              );
              final end = grid.dayEndMinute >= 1440
                  ? day.addDays(1).startInstant
                  : londonToInstant(
                      day.year,
                      day.month,
                      day.day,
                      grid.dayEndMinute ~/ 60,
                      grid.dayEndMinute % 60,
                    );
              final total = end.difference(start);
              final fraction =
                  (details.localPosition.dx / constraints.maxWidth)
                      .clamp(0.0, 1.0);
              final instant = start.add(
                Duration(
                  microseconds:
                      (total.inMicroseconds * fraction).round(),
                ),
              );
              var freeSegment = false;
              for (final segment in segments.requireValue) {
                if (!instant.isBefore(segment.start) &&
                    instant.isBefore(segment.end) &&
                    segment.kind == SegmentKind.free) {
                  freeSegment = true;
                  break;
                }
              }
              onTap(instant, freeSegment);
            },
            child: CustomPaint(
              painter: _RowPainter(
                grid: grid,
                day: day,
                now: now,
                isToday: isToday,
                segments: segments.requireValue,
                selection: selection,
                colors: colors,
                colorScheme: colorScheme,
              ),
              size: Size(constraints.maxWidth, constraints.maxHeight),
            ),
          );
        },
      );
    } else if (segments.hasError) {
      timeline = InkWell(
        onTap: onRetry == null
            ? null
            : () => onRetry!(row.resource.identity),
        child: Center(
          child: Text(
            '${l10n.bookingLoadFailed} · ${l10n.retry}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ),
      );
    } else {
      timeline = Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }

    return Container(
      color: selected
          ? colorScheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      child: Row(
        children: [
          InkWell(
            onTap: () => onTap(selection.start, false),
            child: SizedBox(
              width: _labelWidth,
              child: Padding(
                padding: const EdgeInsets.only(left: 8, right: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
                    ),
                    Text(
                      row.capacity == null
                          ? row.resource.name
                          : l10n.bookingCapacity(row.capacity!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: timeline),
          SizedBox(
            width: _checkWidth,
            child: free
                ? Icon(
                    Icons.check_circle,
                    size: 18,
                    color: colors.bookingFree,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  _HeaderPainter({
    required this.grid,
    required this.day,
    required this.now,
    required this.isToday,
    required this.selection,
    required this.colorScheme,
  });

  final TimeGrid grid;
  final LondonDay day;
  final DateTime now;
  final bool isToday;
  final TimeRange selection;
  final ColorScheme colorScheme;

  DateTime get _start => londonToInstant(
        day.year,
        day.month,
        day.day,
        grid.dayStartMinute ~/ 60,
        grid.dayStartMinute % 60,
      );

  DateTime get _end => grid.dayEndMinute >= 1440
      ? day.addDays(1).startInstant
      : londonToInstant(
          day.year,
          day.month,
          day.day,
          grid.dayEndMinute ~/ 60,
          grid.dayEndMinute % 60,
        );

  double _fraction(DateTime instant) {
    final total = _end.difference(_start).inMicroseconds;
    if (total <= 0) return 0;
    return (instant.difference(_start).inMicroseconds / total).clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final selectionRect = Rect.fromLTRB(
      _fraction(selection.start) * size.width,
      0,
      _fraction(selection.end) * size.width,
      size.height,
    );
    canvas.drawRect(
      selectionRect,
      Paint()..color = colorScheme.primary.withValues(alpha: 0.18),
    );

    var hour = (grid.dayStartMinute / 60).ceil();
    if (hour.isOdd) hour++;
    for (; hour * 60 < grid.dayEndMinute; hour += 2) {
      final instant = londonToInstant(day.year, day.month, day.day, hour);
      if (instant.isBefore(_start) || !instant.isBefore(_end)) continue;
      final x = _fraction(instant) * size.width;
      canvas.drawLine(
        Offset(x, size.height - 6),
        Offset(x, size.height),
        Paint()
          ..color = colorScheme.outlineVariant
          ..strokeWidth = 1,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: hour.toString().padLeft(2, '0'),
          style: TextStyle(
            fontSize: 10,
            color: instant.isBefore(now)
                ? colorScheme.outline
                : colorScheme.onSurfaceVariant,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          math.min(x + 2, size.width - painter.width),
          size.height - painter.height - 7,
        ),
      );
    }

    if (isToday && !now.isBefore(_start) && now.isBefore(_end)) {
      final x = _fraction(now) * size.width;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.orange
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_HeaderPainter oldDelegate) {
    return oldDelegate.selection != selection ||
        oldDelegate.now != now ||
        oldDelegate.isToday != isToday ||
        oldDelegate.grid != grid ||
        oldDelegate.day != day;
  }
}

class _RowPainter extends CustomPainter {
  _RowPainter({
    required this.grid,
    required this.day,
    required this.now,
    required this.isToday,
    required this.segments,
    required this.selection,
    required this.colors,
    required this.colorScheme,
  });

  final TimeGrid grid;
  final LondonDay day;
  final DateTime now;
  final bool isToday;
  final List<Segment> segments;
  final TimeRange selection;
  final BookingColors colors;
  final ColorScheme colorScheme;

  DateTime get _start => londonToInstant(
        day.year,
        day.month,
        day.day,
        grid.dayStartMinute ~/ 60,
        grid.dayStartMinute % 60,
      );

  DateTime get _end => grid.dayEndMinute >= 1440
      ? day.addDays(1).startInstant
      : londonToInstant(
          day.year,
          day.month,
          day.day,
          grid.dayEndMinute ~/ 60,
          grid.dayEndMinute % 60,
        );

  double _fraction(DateTime instant) {
    final total = _end.difference(_start).inMicroseconds;
    if (total <= 0) return 0;
    return (instant.difference(_start).inMicroseconds / total).clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final segment in segments) {
      final left = _fraction(segment.start) * size.width;
      final right = _fraction(segment.end) * size.width;
      if (right <= left) continue;
      final rect = Rect.fromLTRB(left, 0, right, size.height);
      switch (segment.kind) {
        case SegmentKind.free:
          canvas.drawRect(
            rect,
            Paint()..color = colors.bookingFree.withValues(alpha: 0.55),
          );
        case SegmentKind.booked:
          canvas.drawRect(rect, Paint()..color = colors.bookingBusy);
        case SegmentKind.closed:
          canvas.drawRect(rect, Paint()..color = colors.bookingClosed);
          _paintHatch(canvas, rect);
        case SegmentKind.past:
          canvas.drawRect(
            rect,
            Paint()
              ..color = colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.7,
              ),
          );
      }
    }

    final selectionRect = Rect.fromLTRB(
      _fraction(selection.start) * size.width,
      0,
      _fraction(selection.end) * size.width,
      size.height,
    );
    if (selectionRect.width > 0) {
      canvas.drawRect(
        selectionRect,
        Paint()..color = colorScheme.primary.withValues(alpha: 0.22),
      );
    }

    if (isToday && !now.isBefore(_start) && now.isBefore(_end)) {
      final x = _fraction(now) * size.width;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.orange
          ..strokeWidth = 1.5,
      );
    }
  }

  void _paintHatch(Canvas canvas, Rect rect) {
    final paint = Paint()
      ..color = colorScheme.outlineVariant
      ..strokeWidth = 0.7;
    const spacing = 5.0;
    for (var x = rect.left - rect.height; x < rect.right; x += spacing) {
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset(x + rect.height, rect.top),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RowPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.selection != selection ||
        oldDelegate.now != now ||
        oldDelegate.isToday != isToday ||
        oldDelegate.colors != colors ||
        oldDelegate.colorScheme != colorScheme ||
        oldDelegate.grid != grid ||
        oldDelegate.day != day;
  }
}
