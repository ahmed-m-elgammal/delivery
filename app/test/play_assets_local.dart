// Local-only: renders the Play listing graphics (icon 512x512, feature
// graphic 1024x500) from the app's own brand assets and fonts.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

const _out = '/downloads/play-shots';
const _brand = Color(0xFFBE123C);
const _brandDeep = Color(0xFF9F1239);

void main() {
  setUpAll(loadBrandFonts);

  Future<void> render(
    WidgetTester tester,
    String file,
    Size size,
    Widget child,
  ) async {
    final key = GlobalKey();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Material(child: child),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
    });
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    Uint8List? png;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
    });
    Directory(_out).createSync(recursive: true);
    File('$_out/$file').writeAsBytesSync(png!);
    // ignore: avoid_print
    print('wrote $_out/$file (${png!.length} bytes)');
  }

  Widget mark(double size) => Image.asset(
    'assets/brand/marketak_mark.png',
    package: 'shared_ui',
    width: size,
    height: size,
    fit: BoxFit.contain,
  );

  testWidgets('icon 512', (tester) async {
    await render(
      tester,
      'icon-512.png',
      const Size(512, 512),
      const ColoredBox(color: _brand),
    );
    // draw the mark on top of the crimson square
    final key2 = GlobalKey();
    tester.view.physicalSize = const Size(512, 512);
    tester.view.devicePixelRatio = 1.0;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key2,
          child: SizedBox(
            width: 512,
            height: 512,
            child: ColoredBox(
              color: _brand,
              child: Center(child: mark(300)),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
    });
    await tester.pump();
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(key2));
    Uint8List? png;
    await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
    });
    File('$_out/icon-512.png').writeAsBytesSync(png!);
    // ignore: avoid_print
    print('wrote $_out/icon-512.png (${png!.length} bytes)');
  });

  testWidgets('feature graphic 1024x500', (tester) async {
    await render(
      tester,
      'feature-1024x500.png',
      const Size(1024, 500),
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_brand, _brandDeep],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              mark(132),
              const SizedBox(height: 18),
              const Text(
                'Marketak',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontFamilyFallback: ['NotoSansArabic'],
                  fontSize: 64,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ماركتك',
                style: TextStyle(
                  fontFamily: 'NotoSansArabic',
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  });
}
