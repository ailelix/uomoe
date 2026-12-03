import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/theme.dart';

import 'floor_plan.dart';

enum RoomState {
  /// Free for the whole selected time.
  free,

  /// Booked by someone else during the selected time.
  busy,

  /// The student's own booking overlaps the selected time.
  mine,

  /// Occupancy not loaded yet.
  loading,
}

/// Fits [content] into [viewport] with uniform scale and centres it.
///
/// [obscured] is the part of the viewport covered by overlays (the timeline
/// sheet, floor buttons); the content is centred in what is left.
Matrix4 fitTransform(
  Rect content,
  Size viewport, {
  double padding = 16,
  EdgeInsets obscured = EdgeInsets.zero,
}) {
  final visible = obscured.deflateRect(Offset.zero & viewport);
  final availableWidth = math.max(0.0, visible.width - padding * 2);
  final availableHeight = math.max(0.0, visible.height - padding * 2);
  final width = content.width > 0 ? content.width : viewport.width;
  final height = content.height > 0 ? content.height : viewport.height;
  var scale = math.min(
    availableWidth > 0 ? availableWidth / width : 1.0,
    availableHeight > 0 ? availableHeight / height : 1.0,
  );
  if (!scale.isFinite || scale <= 0) scale = 1;
  final dx =
      visible.left +
      (visible.width - content.width * scale) / 2 -
      content.left * scale;
  final dy =
      visible.top +
      (visible.height - content.height * scale) / 2 -
      content.top * scale;
  return Matrix4.identity()
    ..translateByDouble(dx, dy, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}

/// The floor, scaled to fit the visible part of its box with a margin, then
/// zoomable and pannable (pinch, drag, mouse wheel). Painting happens in
/// screen space with the combined transform, so labels stay crisp and walls
/// keep their width at any zoom. The background stays transparent; walls are
/// drawn in the foreground colour.
class FloorPlanView extends StatefulWidget {
  const FloorPlanView({
    super.key,
    required this.floor,
    required this.stateByResourceId,
    required this.selectedResourceId,
    required this.resourceIdByRoom,
    required this.onRoomTap,
    this.obscured = EdgeInsets.zero,
    this.controlsPadding = const EdgeInsets.all(10),
  });

  /// Viewport area hidden behind overlays; fitting avoids it.
  final EdgeInsets obscured;

  /// Where the reset-view button sits, from the bottom-right corner.
  final EdgeInsets controlsPadding;

  final FloorPlanFloor floor;
  final Map<String, RoomState> stateByResourceId;
  final String? selectedResourceId;
  final Map<FloorPlanRoom, String> resourceIdByRoom;
  final ValueChanged<String> onRoomTap;

  /// Taps this close (screen pixels) to a bookable room still hit it: on long
  /// floors rooms can be only a few pixels wide.
  static const double tapTolerance = 12;

  /// How far the student can zoom in beyond the fitted view.
  static const double maxZoom = 8;

  @override
  State<FloorPlanView> createState() => _FloorPlanViewState();

  /// Resource of the bookable room at [screen] (or the nearest one within
  /// [tapTolerance]), or null.
  @visibleForTesting
  String? roomAt(Offset screen, Matrix4 transform) {
    final scale = transform.getMaxScaleOnAxis();
    final inverse = Matrix4.tryInvert(transform);
    if (inverse == null || scale <= 0) return null;
    final point = MatrixUtils.transformPoint(inverse, screen);
    String? nearest;
    var nearestDistance = tapTolerance / scale;
    for (final entry in resourceIdByRoom.entries) {
      final room = entry.key;
      if (room.contains(point)) return entry.value;
      final distance = _distanceToRect(room.bounds, point);
      if (distance <= nearestDistance) {
        nearest = entry.value;
        nearestDistance = distance;
      }
    }
    return nearest;
  }
}

class _FloorPlanViewState extends State<FloorPlanView>
    with SingleTickerProviderStateMixin {
  /// Zoom/pan on top of the fitted view; identity = the fitted view.
  final TransformationController _zoom = TransformationController();
  late final AnimationController _reset = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  )..addListener(_onResetTick);
  Matrix4Tween? _resetTween;

  @override
  void didUpdateWidget(FloorPlanView old) {
    super.didUpdateWidget(old);
    // A new floor starts from the fitted view again.
    if (old.floor != widget.floor) {
      _reset.stop();
      _zoom.value = Matrix4.identity();
    }
  }

  @override
  void dispose() {
    _reset.dispose();
    _zoom.dispose();
    super.dispose();
  }

  bool get _zoomed => !_zoom.value.isIdentity();

  void _onResetTick() {
    final tween = _resetTween;
    if (tween == null) return;
    _zoom.value = tween.evaluate(
      CurvedAnimation(parent: _reset, curve: Curves.easeOut),
    );
  }

  void _resetView() {
    _resetTween = Matrix4Tween(begin: _zoom.value, end: Matrix4.identity());
    _reset.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final colors = theme.extension<BookingColors>() ?? BookingColors.light;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 400,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 400,
        );
        final fit = fitTransform(
          Offset.zero & widget.floor.size,
          viewport,
          padding: 16,
          obscured: widget.obscured,
        );
        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _zoom,
                  builder: (context, _) => CustomPaint(
                    size: viewport,
                    painter: _FloorPlanPainter(
                      floor: widget.floor,
                      transform: _zoom.value.multiplied(fit),
                      stateByResourceId: widget.stateByResourceId,
                      selectedResourceId: widget.selectedResourceId,
                      resourceIdByRoom: widget.resourceIdByRoom,
                      colors: colors,
                      colorScheme: theme.colorScheme,
                      labelStyle:
                          theme.textTheme.labelSmall ?? const TextStyle(),
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              ),
              // Gestures only; the painting above follows its controller.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapUp: (details) {
                    final id = widget.roomAt(
                      details.localPosition,
                      _zoom.value.multiplied(fit),
                    );
                    if (id != null) widget.onRoomTap(id);
                  },
                  child: InteractiveViewer(
                    transformationController: _zoom,
                    minScale: 1,
                    maxScale: FloorPlanView.maxZoom,
                    onInteractionStart: (_) => _reset.stop(),
                    child: SizedBox.fromSize(size: viewport),
                  ),
                ),
              ),
              Positioned(
                right: widget.controlsPadding.right,
                bottom: widget.controlsPadding.bottom,
                child: AnimatedBuilder(
                  animation: _zoom,
                  builder: (context, _) => AnimatedOpacity(
                    opacity: _zoomed ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: IgnorePointer(
                      ignoring: !_zoomed,
                      child: IconButton.filledTonal(
                        tooltip: l10n.bookingMapReset,
                        onPressed: _resetView,
                        icon: const Icon(Icons.fit_screen_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

double _distanceToRect(Rect r, Offset p) {
  final dx = math.max(0.0, math.max(r.left - p.dx, p.dx - r.right));
  final dy = math.max(0.0, math.max(r.top - p.dy, p.dy - r.bottom));
  return math.sqrt(dx * dx + dy * dy);
}

class _FloorPlanPainter extends CustomPainter {
  _FloorPlanPainter({
    required this.floor,
    required this.transform,
    required this.stateByResourceId,
    required this.selectedResourceId,
    required this.resourceIdByRoom,
    required this.colors,
    required this.colorScheme,
    required this.labelStyle,
    required this.textScaler,
  });

  final FloorPlanFloor floor;
  final Matrix4 transform;
  final Map<String, RoomState> stateByResourceId;
  final String? selectedResourceId;
  final Map<FloorPlanRoom, String> resourceIdByRoom;
  final BookingColors colors;
  final ColorScheme colorScheme;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  Color _fill(RoomState state) => switch (state) {
    RoomState.free => colors.bookingFree,
    RoomState.busy => colors.bookingBusy,
    RoomState.mine => colors.bookingMine,
    RoomState.loading => colorScheme.onSurface.withValues(alpha: 0.12),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final scale = transform.getMaxScaleOnAxis();
    final wall = colorScheme.onSurface;

    canvas.save();
    canvas.transform(transform.storage);
    // The bundled floors are cropped around the bookable rooms; corridors
    // and halls crossing the frame are cut off at its edge here.
    canvas.clipRect(Offset.zero & floor.size);

    // Bookable rooms are filled; everything else is just walls on the
    // transparent background.
    for (final room in floor.rooms) {
      final id = resourceIdByRoom[room];
      if (id == null) continue;
      final state = stateByResourceId[id] ?? RoomState.loading;
      canvas.drawPath(room.path, Paint()..color = _fill(state));
    }

    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 / scale
      ..strokeJoin = StrokeJoin.round
      ..color = wall.withValues(alpha: 0.55);
    final bold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8 / scale
      ..strokeJoin = StrokeJoin.round
      ..color = wall.withValues(alpha: 0.9);
    for (final room in floor.rooms) {
      canvas.drawPath(
        room.path,
        resourceIdByRoom.containsKey(room) ? bold : thin,
      );
    }

    // Selection last so no neighbouring room covers it.
    for (final entry in resourceIdByRoom.entries) {
      if (entry.value != selectedResourceId) continue;
      canvas.drawPath(
        entry.key.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 / scale
          ..strokeJoin = StrokeJoin.round
          ..color = colorScheme.primary,
      );
    }
    canvas.restore();

    // Labels in screen space so they stay crisp and readable.
    final prefix = sharedLabelPrefix([
      for (final room in resourceIdByRoom.keys)
        if (room.label != null) room.label!,
    ]);
    final baseSize = labelStyle.fontSize ?? 11;
    for (final entry in resourceIdByRoom.entries) {
      final room = entry.key;
      final label = room.label;
      if (label == null || label.isEmpty) continue;
      // Keep clear of the thick room walls.
      final inner = MatrixUtils.transformRect(
        transform,
        room.bounds,
      ).deflate(2.5);
      if (inner.isEmpty) continue;
      final texts = [
        label,
        if (prefix != null && label.startsWith(prefix))
          label.substring(prefix.length),
      ];
      final color = _labelColor(stateByResourceId[entry.value]);
      final fit = _fitLabel(texts, inner, baseSize, color);
      if (fit == null) continue;
      final (painter, vertical) = fit;
      canvas.save();
      canvas.translate(inner.center.dx, inner.center.dy);
      if (vertical) canvas.rotate(-math.pi / 2);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
    }
  }

  /// The largest readable way to put one of [texts] (full label first, then
  /// the short one) inside [box]: horizontal, or turned 90° in tall rooms,
  /// shrinking the font down to [_minLabelSize].
  (TextPainter, bool)? _fitLabel(
    List<String> texts,
    Rect box,
    double baseSize,
    Color color,
  ) {
    final tall = box.height > box.width;
    for (var size = baseSize; size >= _minLabelSize; size -= 1) {
      for (final text in texts) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: labelStyle.copyWith(
              color: color,
              fontSize: size,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              height: 1,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout();
        if (painter.width <= box.width && painter.height <= box.height) {
          return (painter, false);
        }
        if (tall &&
            painter.width <= box.height &&
            painter.height <= box.width) {
          return (painter, true);
        }
      }
    }
    return null;
  }

  static const double _minLabelSize = 8;

  /// Black or white, whichever reads better on the room's fill.
  Color _labelColor(RoomState? state) {
    if (state == null || state == RoomState.loading) {
      return colorScheme.onSurface;
    }
    final fill = _fill(state);
    return fill.computeLuminance() > 0.35 ? Colors.black : Colors.white;
  }

  @override
  bool shouldRepaint(_FloorPlanPainter old) {
    return old.floor != floor ||
        old.transform != transform ||
        old.selectedResourceId != selectedResourceId ||
        !mapEquals(old.stateByResourceId, stateByResourceId) ||
        old.colorScheme != colorScheme ||
        old.colors != colors ||
        old.labelStyle != labelStyle ||
        old.textScaler != textScaler;
  }
}

/// Prefix every label on a floor shares up to its last dot, e.g. `1A.` for
/// `1A.007`, `1A.040`…: the floor is already chosen, so the map can drop it
/// when space is tight. Null when there is no such prefix or only one label.
String? sharedLabelPrefix(List<String> labels) {
  if (labels.length < 2) return null;
  var common = labels.first;
  for (final label in labels.skip(1)) {
    var i = 0;
    while (i < common.length && i < label.length && common[i] == label[i]) {
      i++;
    }
    common = common.substring(0, i);
    if (common.isEmpty) return null;
  }
  final dot = common.lastIndexOf('.');
  return dot < 0 ? null : common.substring(0, dot + 1);
}
