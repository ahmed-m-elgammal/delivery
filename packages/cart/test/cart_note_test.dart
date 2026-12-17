import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// The order-level Special request is one field in the app and one note on the
/// order (0232 `orders.note`). It is not copied onto a line: a line note is the
/// customer's words about that dish, and the request is about the whole order.
const _kitchen = Vendor(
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

const _bakery = Vendor(
  id: 'v2',
  nameEn: 'Bakery',
  nameAr: 'مخبز',
  typeEn: 'Bakery',
  typeAr: 'مخبز',
  etaMinMinutes: 15,
  etaMaxMinutes: 20,
  deliveryFeePiasters: 1500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Bread'],
  categoriesAr: ['عيش'],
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

const _tea = Product(
  id: 'p3',
  nameEn: 'Tea',
  nameAr: 'شاي',
  sectionId: 's2',
  pricePiasters: 1500,
  descriptionEn: '',
  descriptionAr: '',
);

const _bread = Product(
  id: 'p4',
  nameEn: 'Baladi bread',
  nameAr: 'عيش بلدي',
  sectionId: 's2',
  pricePiasters: 1000,
  descriptionEn: '',
  descriptionAr: '',
);

/// Keeps the order the view model handed over, so the lines can be read.
class _RecordingOrders extends InMemoryOrdersRepository {
  PlacedOrder? placed;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    placed = order;
    return super.placeOrder(order);
  }
}

void main() {
  test('the special request rides on the order, never on a line', () async {
    final cart = InMemoryCartRepository(
      seed: const [
        CartVendorPart(
          vendor: _kitchen,
          lines: [
            CartLine(product: _shawarma, quantity: 1),
            CartLine(product: _falafel, quantity: 1),
          ],
        ),
        CartVendorPart(
          vendor: _bakery,
          lines: [
            CartLine(product: _tea, quantity: 1),
            CartLine(product: _bread, quantity: 1),
          ],
        ),
      ],
    );
    final orders = _RecordingOrders();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders,
      quoteSource: FixtureQuoteSource(cart),
    );
    await pumpEventQueue();

    vm.setNote('no onions');
    await vm.placeOrder();

    // one note in the app, sent as the order's own note; no line carries it,
    // so a two-vendor order cannot put one sentence on two dishes
    expect(vm.note, '');
    expect(orders.placed!.note, 'no onions');
    expect(orders.placed!.lines.map((line) => line.note).toList(), [
      '',
      '',
      '',
      '',
    ]);
    vm.dispose();
  });
}
