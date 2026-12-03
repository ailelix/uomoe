import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/storage/image_cache_store.dart';
import 'package:uomoe/features/html/canvas_html.dart';

// 10x20 red PNG.
const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAoAAAAUCAIAAAA7jDsBAAAAGElEQVR4nGP4z8CAB+GTG5UeDRYGUpIDABWixzlRXTEuAAAAAElFTkSuQmCC';

Future<void> _pumpHtml(WidgetTester tester, String html) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        canvasAccessTokenProvider.overrideWith((ref) async => null),
        imageCacheStoreProvider.overrideWithValue(
          ImageCacheStore(Directory.systemTemp),
        ),
        canvasImageAccountProvider.overrideWithValue('test'),
      ],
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

Future<void> _loadImages(WidgetTester tester) async {
  final images = tester.widgetList<Image>(find.byType(Image)).toList();
  await tester.runAsync(() async {
    for (final image in images) {
      final stream = image.image.resolve(ImageConfiguration.empty);
      final completer = Completer<void>();
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, _) {
          stream.removeListener(listener);
          if (!completer.isCompleted) completer.complete();
        },
        onError: (error, stack) {
          stream.removeListener(listener);
          if (!completer.isCompleted) completer.completeError(error, stack);
        },
      );
      stream.addListener(listener);
      await completer.future;
    }
  });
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

  testWidgets('presentation-table avatars no longer squeeze the name column', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpHtml(
      tester,
      '<table role="presentation" border="0" cellpadding="10px" '
      'cellspacing="10px" style="width: 90%; margin-left: auto; '
      'margin-right: auto; height: 208px;">'
      '<tr><td style="width: 16.242%;">'
      '<img src="$_png" width="200" height="267"></td>'
      '<td style="width: 83.758%;">'
      '<p>Dr. Alex Morgan (Unit Lead)</p>'
      '<p>Email: <a href="mailto:t@example.com">alex.morgan@university.example</a></p>'
      '<p>Office: Building B12</p></td></tr>'
      '</table>',
    );

    // The avatar is capped instead of forcing a 200px column.
    final avatar = tester.getSize(find.byType(Image));
    expect(avatar.width, lessThanOrEqualTo(96));

    // The name column therefore gets a readable width and the row no longer
    // balloons to the avatar's 267px intrinsic height.
    final name = tester.getSize(
      find.text('Dr. Alex Morgan (Unit Lead)', findRichText: true),
    );
    expect(name.width, greaterThan(150));
    expect(name.height, lessThan(70));
  });

  testWidgets('tapping a loaded image opens an in-page zoom overlay', (
    tester,
  ) async {
    await _pumpHtml(tester, '<p>before</p><img src="$_png">');
    await _loadImages(tester);

    await tester.tap(find.byType(Image));
    await tester.pump();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('Open link'), findsNothing);
    await _loadImages(tester);

    // Tapping the image keeps the viewer open.
    await tester.tap(find.byType(Image).last);
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    // Tapping the dark area around the image dismisses the overlay.
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('an image wrapped in a link keeps its link in the viewer', (
    tester,
  ) async {
    await _pumpHtml(
      tester,
      '<a href="https://example.com/article"><img src="$_png"></a>',
    );
    await _loadImages(tester);

    await tester.tap(find.byType(Image));
    await tester.pump();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('Open link'), findsOneWidget);
  });

  testWidgets('code block ignores the Canvas padding-left', (tester) async {
    await _pumpHtml(
      tester,
      '<p>Body text</p>'
      '<pre style="padding-left: 40px;">SELECT 1;</pre>',
    );

    final bodyLeft = tester.getTopLeft(
      find.text('Body text', findRichText: true),
    );
    final codeLeft = tester.getTopLeft(
      find.text('SELECT 1;', findRichText: true),
    );
    expect((codeLeft.dx - bodyLeft.dx).abs(), lessThan(20));
  });
}
