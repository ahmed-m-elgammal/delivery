import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A vendor the fake menu does not serve, so the cart can hold another shop.
const _otherVendor = Vendor(
  id: 'rokna-cafe',
  nameEn: 'Rokna Cafe',
  nameAr: 'روكنا كافيه',
  typeEn: 'Cafe',
  typeAr: 'كافيه',
  etaMinMinutes: 20,
  etaMaxMinutes: 25,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح ٩ ص - ١١ م',
  categoriesEn: ['Breakfast'],
  categoriesAr: ['فطار'],
  fleet: DeliveryFleet.marketak,
);

const _otherProduct = Product(
  id: 'rokna-latte',
  nameEn: 'Latte',
  nameAr: 'لاتيه',
  sectionId: 'drinks',
  pricePiasters: 4000,
  descriptionEn: 'Espresso and milk',
  descriptionAr: 'إسبريسو ولبن',
);

InMemoryCartRepository _cartWithAnotherVendor() => InMemoryCartRepository(
  seed: const [
    CartVendorPart(
      vendor: _otherVendor,
      lines: [CartLine(product: _otherProduct, quantity: 1)],
    ),
  ],
);

Widget _host(InMemoryCartRepository cart) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: VendorScreen(
    vendorId: 'abu-tarek',
    repository: const FakeCatalogRepository(),
    cartRepository: cart,
  ),
);

/// The menu rows sit below the fold of the default test viewport and slivers
/// out of view are not built: scroll them in.
Future<void> _scrollMenuIn(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
  await tester.pumpAndSettle();
}

Future<void> _openVendorPage(WidgetTester tester, InMemoryCartRepository cart) async {
  await tester.pumpWidget(_host(cart));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  await _scrollMenuIn(tester);
}

/// The pinned section chips cover the top of the list, so the add button of the
/// first row built is not always the one a finger can reach: tap the first one
/// that hit-tests.
Future<void> _tapAddOnFirstVisibleRow(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.add_rounded).hitTestable().first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an add from a second vendor asks before it replaces the cart', (
    tester,
  ) async {
    final cart = _cartWithAnotherVendor();
    await _openVendorPage(tester, cart);

    await _tapAddOnFirstVisibleRow(tester);

    expect(find.text('Start a new cart?'), findsOneWidget);
    // the question is open, so the cart is still the other vendor's
    expect(cart.parts.value.single.vendor.id, 'rokna-cafe');
    expect(cart.cart.value.itemCount, 1);
  });

  testWidgets('saying yes replaces the cart with this vendor', (tester) async {
    final cart = _cartWithAnotherVendor();
    await _openVendorPage(tester, cart);

    await _tapAddOnFirstVisibleRow(tester);
    await tester.tap(find.text('Start new cart'));
    await tester.pumpAndSettle();

    expect(find.text('Start a new cart?'), findsNothing);
    expect(cart.parts.value.single.vendor.id, 'abu-tarek');
    expect(cart.cart.value.itemCount, 1);
  });

  testWidgets('keeping the cart leaves it alone', (tester) async {
    final cart = _cartWithAnotherVendor();
    await _openVendorPage(tester, cart);

    await _tapAddOnFirstVisibleRow(tester);
    await tester.tap(find.text('Keep my cart'));
    await tester.pumpAndSettle();

    expect(find.text('Start a new cart?'), findsNothing);
    expect(cart.parts.value.single.vendor.id, 'rokna-cafe');
    expect(cart.cart.value.itemCount, 1);
  });
}
