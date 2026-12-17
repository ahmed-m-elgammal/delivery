import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// The cart is where the customer decides to pay, so its arithmetic is held to
/// two invariants: the items row is the sum of the line totals, and the total
/// is items plus delivery. A total that does not add up is the worst kind of
/// wrong on this screen.
void main() {
  /// A cart with a price on it: the numbers come from the quote, so the tests
  /// wait for the read the way the screen does.
  Future<CartViewModel> buildVm() async {
    final cart = InMemoryCartRepository.fixture();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: FixtureQuoteSource(cart),
    );
    await pumpEventQueue();
    return vm;
  }

  test('the items row is the sum of the line totals', () async {
    final vm = await buildVm();
    addTearDown(vm.dispose);

    final lineSum = vm.parts.fold<int>(
      0,
      (sum, part) =>
          sum +
          part.lines.fold<int>(
            0,
            (lineSum, line) => lineSum + line.totalPiasters,
          ),
    );

    expect(vm.summary.itemsTotalPiasters, lineSum);
    // the fixture's own numbers, so a fixture edit cannot quietly disagree
    expect(lineSum, 9500);
  });

  test('items plus delivery is the total', () async {
    final vm = await buildVm();
    addTearDown(vm.dispose);

    expect(
      vm.summary.totalPiasters,
      vm.summary.itemsTotalPiasters! +
          vm.summary.deliveryPiasters! -
          vm.summary.discountPiasters,
    );
    expect(vm.summary.itemsTotalPiasters, 9500);
    expect(vm.summary.deliveryPiasters, 1500);
    expect(vm.summary.totalPiasters, 11000);
  });

  test('the invariants hold after a quantity change', () async {
    final vm = await buildVm();
    addTearDown(vm.dispose);

    vm.setQuantity('abu-tarek', 'chicken-shawarma', 3);
    await pumpEventQueue();

    final lineSum = vm.parts.fold<int>(
      0,
      (sum, part) =>
          sum +
          part.lines.fold<int>(
            0,
            (lineSum, line) => lineSum + line.totalPiasters,
          ),
    );
    expect(vm.summary.itemsTotalPiasters, lineSum);
    expect(
      vm.summary.totalPiasters,
      vm.summary.itemsTotalPiasters! +
          vm.summary.deliveryPiasters! -
          vm.summary.discountPiasters,
    );
  });
}
