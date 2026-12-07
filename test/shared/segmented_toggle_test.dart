import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/shared/segmented_toggle.dart';

void main() {
  testWidgets('a long label stays on one line and keeps its count visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: SegmentedToggle<int>(
                options: const [
                  SegmentedToggleOption(value: 0, label: 'Inbox'),
                  SegmentedToggleOption(
                    value: 1,
                    label: 'Announcements',
                    count: 4,
                  ),
                ],
                selected: 1,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final label = tester.widget<Text>(find.text('Announcements'));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);

    final count = find.text(' (4)');
    expect(count, findsOneWidget);
    final countWidth = tester.getSize(count).width;
    final countText = tester.widget<Text>(count);
    expect(countText.maxLines, 1);
    // The count is laid out at its natural width, not squeezed.
    final painter = TextPainter(
      text: TextSpan(
        text: ' (4)',
        style: DefaultTextStyle.of(tester.element(count)).style,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    expect(countWidth, closeTo(painter.width, 0.5));
  });

  testWidgets('a label without a count renders no suffix', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SegmentedToggle<int>(
            options: const [
              SegmentedToggleOption(value: 0, label: 'Inbox'),
              SegmentedToggleOption(value: 1, label: 'Announcements'),
            ],
            selected: 0,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.textContaining('('), findsNothing);
  });
}
