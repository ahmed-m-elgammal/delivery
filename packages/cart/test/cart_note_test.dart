import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// The order-level Special request is one field in the app. The backend stores
/// notes per item line and has no order-level note column, so the note rides on
/// the first line of every vendor part: each vendor sees it, and it is never
/// repeated on the other lines of the same part.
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
  test('the special request is copied onto each vendor part once', () async {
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
    );

    vm.setNote('no onions');
    await vm.placeOrder();

    // one note in the app, carried on the first line of every vendor part and
    // never repeated on the other lines of the same part
    expect(vm.note, '');
    expect(orders.placed!.note, 'no onions');
    expect(orders.placed!.lines.map((line) => line.note).toList(), [
      'no onions',
      '',
      'no onions',
      '',
    ]);
    vm.dispose();
  });
}
