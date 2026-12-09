import 'package:cart/cart.dart';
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
    expect(cart.cart.value.itemCount, 2);
    expect(cart.cart.value.totalPiasters, first.pricePiasters * 2);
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

  test('nothing buyable leaves the cart untouched', () async {    final data = await catalog.fetchVendor('v1');
    final cart = InMemoryCartRepository()
      ..addItem(data.vendor, data.products.first);
    final result = await ReorderUseCase(catalog: catalog, cart: cart)(
      _order(const [ReorderLine(vendorId: 'v1', variantId: 'x', quantity: 3)]),
    );
    expect(result.isEmpty, isTrue);
    expect(result.skipped, 3);
    expect(cart.cart.value.itemCount, 1);
  });

  test('a past order with two vendors brings back the first one only', () async {
    final data = await catalog.fetchVendor('v1');
    final cart = InMemoryCartRepository();
    final first = data.products.first;
    final result = await ReorderUseCase(catalog: catalog, cart: cart)(
      _order([
        ReorderLine(vendorId: 'v1', variantId: first.id, quantity: 1),
        ReorderLine(vendorId: 'v2', variantId: first.id, quantity: 2),
      ]),
    );
    expect(result.added, 1, reason: 'the first vendor\'s line is the one that comes back');
    expect(result.skipped, 2, reason: 'the second vendor\'s units are reported, not added');
    expect(cart.parts.value, hasLength(1));
    expect(cart.cart.value.itemCount, 1);
  });
}
