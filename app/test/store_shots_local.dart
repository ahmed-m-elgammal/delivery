// Local-only harness: renders the real screens at phone size and writes
// 1080x1920 PNGs for the Google Play listing. Not committed, not part of CI.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:test_harness/test_harness.dart';

const _outDir = '/downloads/play-shots';

final _rootKey = GlobalKey();

void main() {
  setUpAll(loadBrandFonts);

  Future<void> shoot(
    WidgetTester tester,
    String file,
    Widget home,
    Locale locale,
    List<LocalizationsDelegate<dynamic>> delegates, {
    double scroll = 0,
  }) async {
    // 360x640 logical at dpr 3 is a 1080x1920 phone frame.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: _rootKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: locale,
            theme: brandTestTheme(),
            localizationsDelegates: delegates,
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: home,
          ),
        ),
      );
      // fixture repositories resolve after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    if (scroll > 0) {
      await tester.drag(find.byType(Scrollable).first, Offset(0, -scroll));
    }
    // the tracking screen animates forever, so settle by pumping fixed frames
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
    Uint8List? png;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
    });
    final dir = Directory(_outDir);
    dir.createSync(recursive: true);
    File('$_outDir/$file').writeAsBytesSync(png!);
    // ignore: avoid_print
    print('wrote $_outDir/$file (${png!.length} bytes)');
  }

  Widget home(Locale l) => HomeScreen(
    repository: FakeCatalogRepository(),
    ordersRepository: InMemoryOrdersRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
    onTrackOrder: () {},
    onViewCart: () {},
    onSignIn: () {},
  );

  Widget vendor(Locale l) => VendorScreen(
    vendorId: 'abu-tarek',
    repository: FakeCatalogRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
  );

  Widget cart(Locale l) => CartScreen(
    cartRepository: InMemoryCartRepository.fixture(),
    promoRepository: const FakePromoRepository(),
    ordersRepository: InMemoryOrdersRepository(),
    addressLine: l.languageCode == 'ar'
        ? 'شارع السلام، عمارة 12، الدور 3'
        : 'El Salam St, building 12, floor 3',
    etaLine: l.languageCode == 'ar' ? 'العريش · 8 دقايق' : 'Al Arish · 8 min away',
  );

  Widget tracking(Locale l) =>
      OrderTrackingScreen(repository: InMemoryOrdersRepository());

  const delegates = [
    ...CatalogLocalizations.localizationsDelegates,
    ...CartLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ];

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final tag = locale.languageCode;
    testWidgets('store shots $tag', (tester) async {
      await shoot(tester, '1-home-$tag.png', home(locale), locale, delegates);
      await shoot(
        tester,
        '2-vendor-$tag.png',
        vendor(locale),
        locale,
        delegates,
        scroll: 300,
      );
      await shoot(tester, '3-cart-$tag.png', cart(locale), locale, delegates);
      await shoot(
        tester,
        '4-tracking-$tag.png',
        tracking(locale),
        locale,
        delegates,
      );
    });
  }
}
