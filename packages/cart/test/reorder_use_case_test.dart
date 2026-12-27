import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

PastOrderSummary _order(List<ReorderLine> lines) => PastOrderSummary(
  vendorNameEn: 'V',
  vendorNameAr: 'V',
  date: DateTime(2026, 12, 1),
  itemCount: 3,
  totalPiasters: 0,
  lines: lines,
);

const _vendorOne = Vendor(
  id: 'v1',
  nameEn: 'Vendor One',
  nameAr: 'الأول',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open',
  hoursLineAr: 'مفتوح',
  categoriesEn: ['Meals'],
  categoriesAr: ['وجبات'],
  fleet: DeliveryFleet.marketak,
);

const _vendorTwo = Vendor(
  id: 'v2',
  nameEn: 'Vendor Two',
  nameAr: 'الثاني',
  typeEn: 'Bakery',
  typeAr: 'مخبز',
  etaMinMinutes: 10,
  etaMaxMinutes: 20,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open',
  hoursLineAr: 'مفتوح',
  categoriesEn: ['Bread'],
  categoriesAr: ['عيش'],
  fleet: DeliveryFleet.marketak,
);

const _vendorThree = Vendor(
  id: 'v3',
  nameEn: 'Vendor Three',
  nameAr: 'الثالث',
  typeEn: 'Market',
  typeAr: 'ماركت',
  etaMinMinutes: 15,
  etaMaxMinutes: 25,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open',
  hoursLineAr: 'مفتوح',
  categoriesEn: ['Groceries'],
  categoriesAr: ['بقالة'],
  fleet: DeliveryFleet.marketak,
);

VendorPageData _menu(Vendor vendor, Product product) => VendorPageData(
  vendor: vendor,
  addressEn: 'El Salam St',
  addressAr: 'شارع السلام',
  phones: const ['0100 123 4567'],
  sections: const [],
  products: [product],
);

/// A catalog that answers each vendor with its own menu. The shared fixture
/// answers every id with Abu Tarek's menu, so it cannot show a two-vendor
/// order coming back as two vendors.
class _VendorMenus implements CatalogRepository {
  const _VendorMenus(this.menus);

  final Map<String, VendorPageData> menus;

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      throw UnimplementedError('reorder never reads the home');

  @override
  Future<List<Vendor>> fetchVendorsForMap({double? nearLat, double? nearLon}) =>
      throw UnimplementedError('this test never opens the map');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      menus[vendorId] ?? (throw StateError('no menu for $vendorId'));
}

void main() {
  const catalog = FakeCatalogRepository();

  test('refills the cart from the live menu and skips what is gone', () async {
    final data = await catalog.fetchVendor('v1');
    final cart = InMemoryCartRepository();
    final first = data.products.first;
    final result = await ReorderUseCase(catalog: catalog, cart: cart)(
      _order([
        ReorderLine(vendorId: 'v1', variantId: first.id, quantity: 2),
        const ReorderLine(vendorId: 'v1', variantId: 'gone', quantity: 1),
      ]),
    );
    expect(result.added, 2);
    expect(result.skipped, 1);
    expect(result.skippedVendors, 0);
    expect(cart.cart.value.itemCount, 2);
    expect(cart.cart.value.totalPiasters, first.pricePiasters * 2);
  });

  test('a configured line comes back at the price it was bought for', () async {
    // a menu that sells the shawarma with a required bread choice
    const menus = _VendorMenus({
      'v1': VendorPageData(
        vendor: _vendorOne,
        addressEn: '1 Street',
        addressAr: 'شارع ١',
        phones: ['0100'],
        sections: [
          MenuSection(id: 'popular', nameEn: 'Popular', nameAr: 'الأكثر'),
        ],
        products: [previewShawarma],
      ),
    });
    final cart = InMemoryCartRepository();
    await ReorderUseCase(catalog: menus, cart: cart)(
      _order([
        ReorderLine(
          vendorId: 'v1',
          variantId: previewShawarma.id,
          quantity: 2,
          optionIds: const ['preview-baladi'],
          unitPricePiasters: 7500,
        ),
      ]),
    );
    // the cart shows what the server charged for that line, not the variant's
    // own 7000
    expect(cart.cart.value.totalPiasters, 15000);
    expect(cart.parts.value.single.lines.single.quantity, 2);
  });

  test('replaces what was in the cart', () async {
    final data = await catalog.fetchVendor('v1');
    final cart = InMemoryCartRepository()
      ..addItem(data.vendor, data.products.last);
    await ReorderUseCase(catalog: catalog, cart: cart)(
      _order([
        ReorderLine(
          vendorId: 'v1',
          variantId: data.products.first.id,
          quantity: 1,
        ),
      ]),
    );
    expect(cart.cart.value.itemCount, 1);
  });

  test('nothing buyable leaves the cart untouched', () async {
    final data = await catalog.fetchVendor('v1');
    final cart = InMemoryCartRepository()
      ..addItem(data.vendor, data.products.first);
    final result = await ReorderUseCase(catalog: catalog, cart: cart)(
      _order(const [ReorderLine(vendorId: 'v1', variantId: 'x', quantity: 3)]),
    );
    expect(result.isEmpty, isTrue);
    expect(result.skipped, 3);
    expect(cart.cart.value.itemCount, 1);
  });

  test(
    'a past order from two vendors brings both back into one cart',
    () async {
      // The defect this pins: Order again kept byVendor.keys.first and counted
      // every other vendor's lines as if the menu had lost them, so a
      // two-vendor order came back as one vendor and a warning.
      final shawarma = FakeCatalogRepository.fixtureProduct('chicken-shawarma');
      final grill = FakeCatalogRepository.fixtureProduct('mixed-grill');
      final menu = _VendorMenus({
        'v1': _menu(_vendorOne, shawarma),
        'v2': _menu(_vendorTwo, grill),
      });
      final cart = InMemoryCartRepository();
      final result =
          await ReorderUseCase(
            catalog: menu,
            cart: cart,
            limits: const ReorderLimits(multiVendor: true, maxVendors: 3),
          )(
            _order([
              ReorderLine(vendorId: 'v1', variantId: shawarma.id, quantity: 1),
              ReorderLine(vendorId: 'v2', variantId: grill.id, quantity: 2),
            ]),
          );
      expect(result.added, 3);
      expect(result.skipped, 0);
      expect(result.skippedVendors, 0);
      expect(cart.parts.value, hasLength(2), reason: 'one part per vendor');
      expect(cart.cart.value.itemCount, 3);
      expect(
        cart.cart.value.totalPiasters,
        shawarma.pricePiasters + grill.pricePiasters * 2,
      );
    },
  );

  test(
    'past the cart limit the extra vendors are reported apart, not added',
    () async {
      final shawarma = FakeCatalogRepository.fixtureProduct('chicken-shawarma');
      final grill = FakeCatalogRepository.fixtureProduct('mixed-grill');
      final falafel = FakeCatalogRepository.fixtureProduct('falafel');
      final menu = _VendorMenus({
        'v1': _menu(_vendorOne, shawarma),
        'v2': _menu(_vendorTwo, grill),
        'v3': _menu(_vendorThree, falafel),
      });
      final cart = InMemoryCartRepository();
      final result =
          await ReorderUseCase(
            catalog: menu,
            cart: cart,
            limits: const ReorderLimits(multiVendor: true, maxVendors: 2),
          )(
            _order([
              ReorderLine(vendorId: 'v1', variantId: shawarma.id, quantity: 1),
              ReorderLine(vendorId: 'v2', variantId: grill.id, quantity: 1),
              ReorderLine(vendorId: 'v3', variantId: falafel.id, quantity: 4),
            ]),
          );
      expect(result.added, 2);
      expect(result.skipped, 0, reason: 'nothing is missing from the menu');
      expect(
        result.skippedVendors,
        4,
        reason:
            'the third shop is past max_vendors_per_cart, and it is said so',
      );
      expect(cart.parts.value, hasLength(2));
    },
  );

  test(
    'with the flag off one vendor comes back, as place_order would take',
    () async {
      final shawarma = FakeCatalogRepository.fixtureProduct('chicken-shawarma');
      final grill = FakeCatalogRepository.fixtureProduct('mixed-grill');
      final menu = _VendorMenus({
        'v1': _menu(_vendorOne, shawarma),
        'v2': _menu(_vendorTwo, grill),
      });
      final cart = InMemoryCartRepository();
      final result =
          await ReorderUseCase(
            catalog: menu,
            cart: cart,
            limits: ReorderLimits.oneVendor,
          )(
            _order([
              ReorderLine(vendorId: 'v1', variantId: shawarma.id, quantity: 1),
              ReorderLine(vendorId: 'v2', variantId: grill.id, quantity: 2),
            ]),
          );
      expect(result.added, 1);
      expect(result.skippedVendors, 2);
      expect(cart.parts.value, hasLength(1));
    },
  );

  test(
    'a vendor whose menu cannot be read is skipped, the other still comes back',
    () async {
      final shawarma = FakeCatalogRepository.fixtureProduct('chicken-shawarma');
      final menu = _VendorMenus({'v1': _menu(_vendorOne, shawarma)});
      final cart = InMemoryCartRepository();
      final result =
          await ReorderUseCase(
            catalog: menu,
            cart: cart,
            limits: const ReorderLimits(multiVendor: true, maxVendors: 3),
          )(
            _order([
              ReorderLine(vendorId: 'v1', variantId: shawarma.id, quantity: 1),
              const ReorderLine(
                vendorId: 'v2',
                variantId: 'anything',
                quantity: 2,
              ),
            ]),
          );
      expect(result.added, 1);
      expect(result.skipped, 2);
      expect(result.skippedVendors, 0);
      expect(cart.parts.value, hasLength(1));
    },
  );
}
