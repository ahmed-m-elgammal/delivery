import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A menu whose rows belong to no section at all.
///
/// The list is drawn from the view model's groups, and a row with no section
/// belongs to none of them, so this shop draws nothing. The screen used to guard
/// its empty state on `products.isEmpty`, which is false here - the rows were
/// read - so it drew a bare page under the chips: no message, no way out. The
/// guard is on the rows that are actually drawn.
class _UncategorisedRepository extends CatalogRepository {
  const _UncategorisedRepository();

  @override
  Future<HomeData> fetchHome() => const FakeCatalogRepository().fetchHome();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await const FakeCatalogRepository().fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: base.phones,
      // a section exists, and none of the rows is in it
      sections: const [MenuSection(id: 'grills', nameEn: 'Grills', nameAr: 'مشاوي')],
      products: const [
        Product(
          id: 'loose-1',
          nameEn: 'Loose plate',
          nameAr: 'طبق',
          sectionId: '',
          pricePiasters: 5000,
          descriptionEn: '',
          descriptionAr: '',
        ),
      ],
    );
  }
}

void main() {
  testWidgets('a menu with no drawn rows says so instead of a bare page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const _UncategorisedRepository(),
      cartRepository: InMemoryCartRepository(),
    );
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
          viewModel: vm,
          onCall: (_) {},
          onWhatsApp: (_) {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    // the read did bring a product, and nothing is drawn from it
    expect(vm.products, isNotEmpty);
    expect(vm.groups, isEmpty);
    expect(vm.hasRows, isFalse);
    // so the page says something, and it is the whole-menu sentence, because
    // no section is chosen
    final l10n = CatalogLocalizations.of(
      tester.element(find.byType(VendorScreen)),
    );
    expect(find.text(l10n.emptyMenuTitle), findsOneWidget);
    expect(find.text(l10n.emptySectionTitle), findsNothing);
  });
}
