import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the vendor page in both languages (phone
/// width, taller than a phone so the whole scrolled page is visible),
/// compared against docs/wireframes/2-vendor.png before capture. These
/// PNGs are the screenshots sent to Ali for review (screen-per-PR rule,
/// Telegram 52201666), so they must render real fonts and the real
/// brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 4800),
    double textScale = 1.0,
  }) async {
    // taller than a phone so cover, info card, grid and cart bar all
    // fit one capture
    // a still cannot wait for an entrance animation: motion off, so the
    // cart bar is captured at its final size (AppMotion.turnOffForTests)
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          builder: textScaleBuilder(textScale),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: VendorScreen(
            vendorId: 'abu-tarek',
            repository: const FakeCatalogRepository(),
            cartRepository: InMemoryCartRepository.fixture(),
            // the catalog package holds no platform call, so the app passes
            // these: without them the still shows a page with no Call button,
            // which is not a screen a customer can see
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
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('vendor preview English', (tester) async {
    await preview(tester, const Locale('en'), 'vendor_en');
  });

  testWidgets('vendor preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'vendor_ar');
  });

  // The Arabic vendor page at 1.3: the menu rows and the cart bar are the
  // densest text in the app, so the typeface review needs this size too.
  testWidgets('vendor preview Arabic at 1.3 scale', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'vendor_ar_13',
      size: const Size(1170, 6240),
      textScale: 1.3,
    );
  });

  Future<void> emptySectionPreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final vm = VendorViewModel(
        vendorId: 'abu-tarek',
        repository: const _EmptySectionRepository(),
        cartRepository: InMemoryCartRepository.fixture(),
      );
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
            viewModel: vm,
            onCall: (_) {},
            onWhatsApp: (_) {},
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      vm.selectSection('sweets');
      await tester.pump();
      await tester.pump();
      // the section pill is placed from the chips' measured rects, one
      // frame after the selection: pump it into place so the still does
      // not depend on how many frames the run above happened to draw
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('vendor empty section English', (tester) async {
    await emptySectionPreview(tester, const Locale('en'), 'vendor_empty_en');
  });

  testWidgets('vendor empty section Arabic', (tester) async {
    await emptySectionPreview(tester, const Locale('ar'), 'vendor_empty_ar');
  });
  testWidgets('vendor preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'vendor_tablet_en',
      size: const Size(2502, 4800),
    );
  });

  testWidgets('vendor preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'vendor_tablet_ar',
      size: const Size(2502, 4800),
    );
  });
}

/// A vendor whose "sweets" section has no products, for the
/// empty-section previews.
class _EmptySectionRepository implements CatalogRepository {
  const _EmptySectionRepository();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await const FakeCatalogRepository().fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: base.phones,
      sections: const [
        MenuSection(id: 'sweets', nameEn: 'Sweets', nameAr: 'حلويات'),
      ],
      products: const [],
    );
  }

  @override
  Future<HomeData> fetchHome() => throw UnimplementedError();
}
