import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/theme.dart';

import 'floor_plan.dart';

enum RoomState { free, busy, loading }

/// Fits [content] into [viewport] with uniform scale and centres it.
Matrix4 fitTransform(
  Rect content,
  Size viewport, {
  double padding = 16,
}) {
  final availableWidth = math.max(0.0, viewport.width - padding * 2);
  final availableHeight = math.max(0.0, viewport.height - padding * 2);
  final width = content.width > 0 ? content.width : viewport.width;
  final height = content.height > 0 ? content.height : viewport.height;
  var scale = math.min(
    availableWidth > 0 ? availableWidth / width : 1.0,
    availableHeight > 0 ? availableHeight / height : 1.0,
  );
  if (!scale.isFinite || scale <= 0) scale = 1;
  final dx = (viewport.width - content.width * scale) / 2 -
      content.left * scale;
  final dy = (viewport.height - content.height * scale) / 2 -
      content.top * scale;
  return Matrix4.identity()
    ..translateByDouble(dx, dy, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}

class FloorPlanView extends StatefulWidget {
  const FloorPlanView({
    super.key,
    required this.floor,
    required this.stateByResourceId,
    required this.selectedResourceId,
    required this.resourceIdByRoom,
    required this.onRoomTap,
  });

  final FloorPlanFloor floor;
  final Map<String, RoomState> stateByResourceId;
  final String? selectedResourceId;
  final Map<FloorPlanRoom, String> resourceIdByRoom;
  final ValueChanged<String> onRoomTap;

  @override
  State<FloorPlanView> createState() => _FloorPlanViewState();
}

class _FloorPlanViewState extends State<FloorPlanView> {
  final TransformationController _controller = TransformationController();
  FloorPlanFloor? _fittedFloor;
  Size? _fittedViewport;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Rect _contentRect() {
    Rect? bounds;
    for (final entry in widget.resourceIdByRoom.entries) {
      bounds = bounds == null ? entry.key.bounds : bounds.expandToInclude(entry.key.bounds);
    }
    return bounds ??
        Rect.fromLTWH(
          0,
          0,
          widget.floor.size.width,
          widget.floor.size.height,
        );
  }

  void _fit(Size viewport) {
    final content = _contentRect();
    _controller.value = fitTransform(content, viewport);
  }

  FloorPlanRoom? _roomAt(Offset point) {
    for (final room in widget.floor.rooms.reversed) {
      final resourceId = widget.resourceIdByRoom[room];
      if (resourceId == null) continue;
      if (room.contains(point)) return room;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<BookingColors>() ?? BookingColors.light;
    final colorScheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 400,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 400,
        );
        if (_fittedFloor != widget.floor || _fittedViewport != viewport) {
          _fittedFloor = widget.floor;
          _fittedViewport = viewport;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fit(viewport);
          });
        }
        final fitScale = fitTransform(
          _contentRect(),
          viewport,
        ).getMaxScaleOnAxis();

        return ClipRect(
          child: InteractiveViewer(
            transformationController: _controller,
            constrained: false,
            minScale: fitScale > 0 ? fitScale : 0.1,
            maxScale: (fitScale > 0 ? fitScale : 1) * 8,
            boundaryMargin: const EdgeInsets.all(double.infinity),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final room = _roomAt(details.localPosition);
                final resourceId =
                    room == null ? null : widget.resourceIdByRoom[room];
                if (resourceId != null) widget.onRoomTap(resourceId);
              },
              child: SizedBox(
                width: widget.floor.size.width,
                height: widget.floor.size.height,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final scale = _controller.value.getMaxScaleOnAxis();
                    return CustomPaint(
                      painter: _FloorPlanPainter(
                        floor: widget.floor,
                        stateByResourceId: widget.stateByResourceId,
                        selectedResourceId: widget.selectedResourceId,
                        resourceIdByRoom: widget.resourceIdByRoom,
                        colors: colors,
                        colorScheme: colorScheme,
                        scale: scale <= 0 ? 1 : scale,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FloorPlanPainter extends CustomPainter {
  _FloorPlanPainter({
    required this.floor,
    required this.stateByResourceId,
    required this.selectedResourceId,
    required this.resourceIdByRoom,
    required this.colors,
    required this.colorScheme,
    required this.scale,
  });

  final FloorPlanFloor floor;
  final Map<String, RoomState> stateByResourceId;
  final String? selectedResourceId;
  final Map<FloorPlanRoom, String> resourceIdByRoom;
  final BookingColors colors;
  final ColorScheme colorScheme;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = colorScheme.surfaceContainerHighest;
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5 / scale
      ..color = colorScheme.outlineVariant;
    final selectedPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 / scale
      ..color = colorScheme.primary;

    for (final room in floor.rooms) {
      final resourceId = resourceIdByRoom[room];
      final state = resourceId == null ? null : stateByResourceId[resourceId];
      final fill = switch (state) {
        RoomState.free => colors.bookingFree,
        RoomState.busy => colors.bookingBusy,
        RoomState.loading => colors.bookingBusy.withValues(alpha: 0.5),
        null => colorScheme.surfaceContainerHighest,
      };
      canvas.drawPath(
        room.path,
        backgroundPaint..color = fill,
      );
      canvas.drawPath(room.path, outlinePaint);

      if (resourceId != null && resourceId == selectedResourceId) {
        canvas.drawPath(room.path, selectedPaint);
      }
    }

    for (final room in floor.rooms) {
      final resourceId = resourceIdByRoom[room];
      if (resourceId == null) continue;
      final label = room.label;
      if (label == null || label.isEmpty) continue;
      if (room.bounds.width * scale < 18) continue;
      if (room.bounds.height * scale < 12) continue;

      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 11 / scale,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: room.bounds.width);
      if (painter.width * scale > room.bounds.width * scale - 2) continue;
      painter.paint(
        canvas,
        room.bounds.center - Offset(painter.width / 2, painter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(_FloorPlanPainter oldDelegate) {
    return oldDelegate.floor != floor ||
        oldDelegate.selectedResourceId != selectedResourceId ||
        oldDelegate.scale != scale ||
        !mapEquals(oldDelegate.stateByResourceId, stateByResourceId) ||
        oldDelegate.colorScheme != colorScheme ||
        oldDelegate.colors != colors;
  }
}
