import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Ali: the item has no page of its own any more. A row opens into its item
/// where the row sits, the items around it stay, and one more tap folds it
/// back into a plain row.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpVendor(WidgetTester tester, {Locale locale = const Locale('en')}) async {
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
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
          pricing: const PreviewPricing(),
        ),
      ),
    );
    // the fixture repository answers after a simulated round trip
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  testWidgets('a row opens into its item in place, and closes again', (
    tester,
  ) async {
    await pumpVendor(tester);
    // nothing is open until a row is tapped
    expect(find.byType(ItemExpandedBlock), findsNothing);

    await tester.tap(find.text(previewShawarma.nameEn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    expect(find.byType(ItemExpandedBlock), findsOneWidget);
    // the choices are there, and so are the items around it
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('Baladi bread'), findsOneWidget);
    expect(find.text('Chicken shawarma'), findsOneWidget);

    // the summary folds it back into a plain row
    await tester.tap(find.text(previewShawarma.nameEn));
    await tester.pump();
    expect(find.byType(ItemExpandedBlock), findsNothing);
  });

  testWidgets('adding from the open item writes the choices to the cart', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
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
          cartRepository: cart,
          pricing: const PreviewPricing(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.tap(find.text(previewShawarma.nameEn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    await tester.tap(find.text('Saj bread'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    final line = cart.parts.value.single.lines.single;
    expect(line.options.map((option) => option.id).toList(), ['preview-saj']);
    expect(line.unitPricePiasters, 7500);
  });
}

/// The Abu Tarek fixture menu with one item sold with choices at the top.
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
