import 'package:material_ui/material_ui.dart';

/// Room labels laid out once and reused across frames.
///
/// Zooming and panning repaint the floor every frame, and fitting a label
/// tries several sizes per room; laying each one out afresh made label
/// fitting the most expensive part of a frame. Text, size and colour rarely
/// change between frames, so their layouts are kept until the base style or
/// text scale changes.
class FloorPlanLabelCache {
  TextStyle? _style;
  TextScaler? _textScaler;
  final Map<(String, double, Color), TextPainter> _painters = {};

  TextPainter painter(
    String text,
    double fontSize,
    Color color, {
    required TextStyle style,
    required TextScaler textScaler,
  }) {
    if (style != _style || textScaler != _textScaler) {
      _clear();
      _style = style;
      _textScaler = textScaler;
    }
    return _painters.putIfAbsent(
      (text, fontSize, color),
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout(),
    );
  }

  void dispose() => _clear();

  void _clear() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
  }
}
