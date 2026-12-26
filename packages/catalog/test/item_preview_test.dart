import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of an item opened in place inside the vendor's menu
/// list, in both languages, rendered with the real brand theme and real fonts.
/// These PNGs are the screenshots sent to Ali for review (screen-per-PR rule,
/// Telegram 52201666): the item is open under its row, its choices are showing,
/// and the items around it are still on the page.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    // a still cannot wait for motion, and the cart bar is captured at its final
    // size (AppMotion.turnOffForTests)
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    // phone width, taller than a phone so the whole page is in one capture
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: VendorScreen(
            vendorId: 'abu-tarek',
            repository: const _MenuWithOptions(),
            cartRepository: InMemoryCartRepository(),
            // a preview has no server: the stand-in answers the shape of
            // price_item_line for the choices shown
            pricing: const PreviewPricing(),
            onCall: (_) {},
            onWhatsApp: (_) {},
          ),
        ),
      );
      // fixtures resolve after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.tap(
      find.text(previewShawarma.name(locale.languageCode)),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('item in the menu list preview English', (tester) async {
    await preview(tester, const Locale('en'), 'item_en');
  });

  testWidgets('item in the menu list preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'item_ar');
  });
}

/// The Abu Tarek fixture menu with one item sold with choices at the top, so
/// the previews show a real vendor page with an item opened in it.
class _MenuWithOptions extends CatalogRepository {
  const _MenuWithOptions();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await const FakeCatalogRepository().fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: base.phones,
      sections: base.sections,
      products: [previewShawarma, ...base.products],
    );
  }

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) => throw UnimplementedError();
}
