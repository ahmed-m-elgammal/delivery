import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cart_quote_fake.dart';

import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// The cart re-reads the live menu when it opens, so its line prices and its
/// availability are the live menu's, and Place order waits for that read. The
/// number the customer is charged is the quote's (0079, 0167), re-priced at the
/// tap and held by place_order (0366). A refusal that means the menu moved
/// (item_unavailable) reads it again and drops the line.
const _vendor = Vendor(
  id: 'v1',
  nameEn: 'Demo Kitchen',
  nameAr: 'ديمو كيتشن',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Grills'],
  categoriesAr: ['مشويات'],
  fleet: DeliveryFleet.marketak,
);

const _shawarma = Product(
  id: 'p1',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 's1',
  pricePiasters: 9500,
  descriptionEn: '',
  descriptionAr: '',
);

const _falafel = Product(
  id: 'p2',
  nameEn: 'Falafel',
  nameAr: 'طعمية',
  sectionId: 's1',
  pricePiasters: 5000,
  descriptionEn: '',
  descriptionAr: '',
);

Product _priced(Product product, int pricePiasters, {bool soldOut = false}) =>
    Product(
      id: product.id,
      nameEn: product.nameEn,
      nameAr: product.nameAr,
      sectionId: product.sectionId,
      pricePiasters: pricePiasters,
      descriptionEn: product.descriptionEn,
      descriptionAr: product.descriptionAr,
      soldOut: soldOut,
    );

/// A menu the test controls, and the number of times it was read.
class _Menu implements CatalogRepository {
  _Menu(this.products);

  final List<Product> products;
  int fetches = 0;
  bool fails = false;

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async =>
      throw UnimplementedError();

  @override
  Future<List<Vendor>> fetchVendorsForMap({double? nearLat, double? nearLon}) =>
      throw UnimplementedError('this test never opens the map');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    fetches++;
    if (fails) throw StateError('offline');
    return VendorPageData(
      vendor: _vendor,
      addressEn: '',
      addressAr: '',
      sections: const [],
      products: products,
    );
  }
}

/// Counts placements, so a blocked Place order is visible.
class _CountingOrders extends InMemoryOrdersRepository {
  int placements = 0;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    placements++;
    return super.placeOrder(order);
  }
}

/// Refuses every placement with the backend's own code.
class _RefusingOrders extends InMemoryOrdersRepository {
  _RefusingOrders(this.code);

  final String code;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw OrderFailure(code);
}

InMemoryCartRepository _cart() => InMemoryCartRepository(
  seed: const [
    CartVendorPart(
      vendor: _vendor,
      lines: [
        CartLine(product: _shawarma, quantity: 2),
        CartLine(product: _falafel, quantity: 1),
      ],
    ),
  ],
);

CartViewModel _viewModel(
  CartRepository cart,
  CatalogRepository menu, {
  OrdersRepository? orders,
}) => CartViewModel(
  cartRepository: cart,
  promoRepository: const FakePromoRepository(),
  ordersRepository: orders ?? InMemoryOrdersRepository(),
  catalog: menu,
  quoteSource: FixtureQuoteSource(cart),
);

void main() {
  test(
    'a refresh follows the menu: a new price lands, a gone line drops',
    () async {
      final cart = _cart();
      final menu = _Menu([
        _priced(_shawarma, 10500),
        _priced(_falafel, 5000, soldOut: true),
      ]);
      final vm = _viewModel(cart, menu);

      await vm.refreshParts();

      await pumpEventQueue();

      expect(menu.fetches, 1);
      expect(vm.parts.single.lines.length, 1);
      expect(vm.parts.single.lines.single.product.pricePiasters, 10500);
      expect(vm.summary.itemsTotalPiasters, 21000);
      expect(vm.linesChanged, isTrue);
      expect(vm.refreshing, isFalse);
      vm.dispose();
    },
  );

  test('the cart is read once when it opens, not on every build', () async {
    final cart = _cart();
    final menu = _Menu([_priced(_shawarma, 9500), _priced(_falafel, 5000)]);
    final vm = _viewModel(cart, menu);

    await vm.refreshParts();

    await pumpEventQueue();
    await vm.refreshParts();
    await pumpEventQueue();

    expect(menu.fetches, 1);
    expect(vm.linesChanged, isFalse);
    vm.dispose();
  });

  test('a refusal that moved the menu reads it again', () async {
    final cart = _cart();
    final menu = _Menu([_priced(_shawarma, 9500), _priced(_falafel, 5000)]);
    final vm = _viewModel(cart, menu);

    await vm.refreshParts();

    await pumpEventQueue();
    await vm.refreshParts(force: true);
    await pumpEventQueue();

    expect(menu.fetches, 2);
    vm.dispose();
  });

  test('Place order waits while the cart is being read', () async {
    final cart = _cart();
    final menu = _Menu([_priced(_shawarma, 9500), _priced(_falafel, 5000)]);
    final orders = _CountingOrders();
    final vm = _viewModel(cart, menu, orders: orders);

    final reading = vm.refreshParts();
    expect(vm.refreshing, isTrue);
    await vm.placeOrder();
    await pumpEventQueue();
    expect(orders.placements, 0);
    await reading;
    expect(vm.refreshing, isFalse);

    await vm.placeOrder();

    await pumpEventQueue();
    expect(orders.placements, 1);
    vm.dispose();
  });

  test('item_unavailable drops the line and says the cart changed', () async {
    final cart = _cart();
    final menu = _Menu([
      _priced(_shawarma, 9500),
      _priced(_falafel, 5000, soldOut: true),
    ]);
    final vm = _viewModel(
      cart,
      menu,
      orders: _RefusingOrders('place_order:item_unavailable'),
    );
    // the price lands before the order is placed, as it does on the screen
    await pumpEventQueue();

    await vm.placeOrder();

    await pumpEventQueue();

    expect(vm.placementFailed, isTrue);
    expect(vm.placementFailureCode, 'place_order:item_unavailable');
    expect(menu.fetches, 1);
    expect(vm.parts.single.lines.length, 1);
    expect(vm.parts.single.lines.single.product.id, 'p1');
    expect(vm.linesChanged, isTrue);
    vm.dispose();
  });

  test('a refusal that is not about the menu does not read it again', () async {
    final cart = _cart();
    final menu = _Menu([_priced(_shawarma, 9500), _priced(_falafel, 5000)]);
    final vm = _viewModel(
      cart,
      menu,
      orders: _RefusingOrders('place_order:vendor_closed'),
    );
    // the price lands before the order is placed, as it does on the screen
    await pumpEventQueue();

    await vm.placeOrder();

    await pumpEventQueue();

    expect(vm.placementFailed, isTrue);
    expect(menu.fetches, 0);
    expect(vm.parts.single.lines.length, 2);
    vm.dispose();
  });

  test('a menu that cannot be read keeps the cart as it is', () async {
    final cart = _cart();
    final menu = _Menu(const [])..fails = true;
    final vm = _viewModel(cart, menu);

    await vm.refreshParts();

    await pumpEventQueue();

    expect(vm.parts.single.lines.length, 2);
    expect(vm.summary.itemsTotalPiasters, 24000);
    expect(vm.linesChanged, isFalse);
    vm.dispose();
  });

  test('an empty cart has nothing to read', () async {
    final menu = _Menu([_priced(_shawarma, 9500)]);
    final vm = _viewModel(InMemoryCartRepository(), menu);

    await vm.refreshParts();

    await pumpEventQueue();

    expect(menu.fetches, 0);
    vm.dispose();
  });

  test('a build with no backend reads nothing and orders at once', () async {
    final cart = _cart();
    final orders = _CountingOrders();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders,
      quoteSource: FixtureQuoteSource(cart),
    );

    await vm.refreshParts();

    await pumpEventQueue();
    expect(vm.refreshing, isFalse);
    await vm.placeOrder();
    await pumpEventQueue();
    expect(orders.placements, 1);
    vm.dispose();
  });
}
