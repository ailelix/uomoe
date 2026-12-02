import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/features/html/canvas_html.dart';

// 10x20 red PNG.
const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAoAAAAUCAIAAAA7jDsBAAAAGElEQVR4nGP4z8CAB+GTG5UeDRYGUpIDABWixzlRXTEuAAAAAElFTkSuQmCC';

Future<void> _pumpHtml(WidgetTester tester, String html) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [canvasAccessTokenProvider.overrideWith((ref) async => null)],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: CanvasHtml(html: html)),
        ),
      ),
    ),
  );
  // HtmlWidget builds large documents asynchronously.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  testWidgets('table CSS height is a minimum, so content still counts', (
    tester,
  ) async {
    final rows = List.generate(
      12,
      (i) =>
          '<tr style="height: 20px;"><td style="height: 20px;">'
          '<p>Row $i line one</p><p>Row $i line two</p></td></tr>',
    ).join();
    await _pumpHtml(
      tester,
      '<table style="height: 50px;"><tbody>$rows</tbody></table>',
    );

    expect(tester.getSize(find.byType(CanvasHtml)).height, greaterThan(300));
  });

  testWidgets('images keep their aspect ratio instead of stretching', (
    tester,
  ) async {
    await _pumpHtml(
      tester,
      '<table><tr><td style="width: 80%;"><img src="$_png"></td>'
      '<td><p>a</p><p>b</p><p>c</p></td></tr></table>',
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.contain);
  });
}
