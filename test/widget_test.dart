import 'package:flutter_test/flutter_test.dart';

import 'package:uomoe/main.dart';

void main() {
  testWidgets('App starts and shows the home page', (tester) async {
    await tester.pumpWidget(const UomoeApp());

    expect(find.text('uomoe'), findsWidgets);
  });
}
