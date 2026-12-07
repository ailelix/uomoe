import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/features/booking/floor_plan/floor_plan_labels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FloorPlanLabelCache cache;
  const style = TextStyle(fontSize: 11);
  const scaler = TextScaler.noScaling;

  setUp(() => cache = FloorPlanLabelCache());
  tearDown(() => cache.dispose());

  TextPainter label(
    String text,
    double size, {
    Color color = Colors.black,
    TextStyle base = style,
  }) => cache.painter(text, size, color, style: base, textScaler: scaler);

  test('lays a label out at the requested size', () {
    final painter = label('1A.007', 9);

    expect(painter.text!.style!.fontSize, 9);
    expect(painter.width, greaterThan(0));
  });

  test('reuses the layout for the same text, size and colour', () {
    expect(label('1A.007', 9), same(label('1A.007', 9)));
  });

  test('lays out again when size or colour differ', () {
    final base = label('1A.007', 9);

    expect(label('1A.007', 10), isNot(same(base)));
    expect(label('1A.007', 9, color: Colors.white), isNot(same(base)));
  });

  test('drops old layouts when the base style changes', () {
    final before = label('1A.007', 9);
    final after = label('1A.007', 9, base: style.copyWith(fontFamily: 'X'));

    expect(after, isNot(same(before)));
  });
}
