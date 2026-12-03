import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/storage/image_cache_store.dart';
import 'package:uomoe/features/html/canvas_html.dart';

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
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  testWidgets('body text sits under a SelectionArea so it can be copied', (
    tester,
  ) async {
    await _pumpHtml(tester, '<p>Hello world</p>');

    expect(
      find.ancestor(
        of: find.textContaining('Hello world', findRichText: true),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );
  });

  testWidgets('pre blocks get a copy button that copies the code', (
    tester,
  ) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpHtml(
      tester,
      '<p>Intro</p><pre>DB_HOST= [HOST]\nSERVER_PORT=8081\n</pre>'
      '<p>Inline <code>x</code> only</p>',
    );

    final button = find.byKey(const ValueKey('code-block-copy'));
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    expect(clipboard, 'DB_HOST= [HOST]\nSERVER_PORT=8081');
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(Icons.content_copy), findsOneWidget);
  });

  test('codeBlockText turns <br> into newlines and nested tags into text', () {
    final pre = html_parser
        .parseFragment('<pre><code>a <b>b</b><br>c<br></code></pre>')
        .children
        .single;
    expect(codeBlockText(pre), 'a b\nc');
  });
}
