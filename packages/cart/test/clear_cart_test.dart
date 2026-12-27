import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// Clear all (Ali, 27 Dec): six items and no way out but one at a time. The
/// button asks once, then everything goes together - the lines, the saved
/// time the next shop would inherit, and the device copy the home cache draws
/// on the next launch.
void main() {
  test('clearing takes every line, the code and the saved time with it', () async {
    final cart = InMemoryCartRepository.fixture();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: FixtureQuoteSource(cart),
    );
    await pumpEventQueue();
    expect(vm.isEmpty, isFalse);

    await cart.saveSlot(DateTime(2026, 12, 27, 20, 30));
    expect(cart.savedSlot, isNotNull);

    vm.clearCart();
    await pumpEventQueue();

    expect(vm.isEmpty, isTrue);
    expect(cart.parts.value, isEmpty);
    expect(cart.cart.value.itemCount, 0);
    // the next shop must not inherit the time this cart was for
    expect(cart.savedSlot, isNull);
    vm.dispose();
  });
}
