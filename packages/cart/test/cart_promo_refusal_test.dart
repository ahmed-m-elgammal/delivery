import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// place_order applies the promo inside the order's transaction and rolls the
/// whole order back when the code is refused (0045). The cart still shows the
/// discount it priced earlier, so checkout has to drop the code: otherwise the
/// customer reads a total the server will never charge.
class _RefusingOrders extends InMemoryOrdersRepository {
  _RefusingOrders(this.code);

  final String code;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw OrderFailure(code);
}

/// A priced cart: a code is priced against the delivery fee, so the view model
/// is given a quote before a code can apply.
Future<CartViewModel> _viewModel(String code) async {
  final cart = InMemoryCartRepository.fixture();
  final vm = CartViewModel(
    cartRepository: cart,
    promoRepository: const FakePromoRepository(),
    ordersRepository: _RefusingOrders(code),
    quoteSource: FixtureQuoteSource(cart),
  );
  await pumpEventQueue();
  return vm;
}

void main() {
  for (final code in const [
    'place_order:promo_already_used',
    'place_order:promo_not_found',
    'place_order:promo_exhausted',
    'place_order:promo_not_in_period',
    'place_order:promo_already_applied',
  ]) {
    test('$code drops the applied code and its discount', () async {
      final vm = await _viewModel(code);
      await vm.applyPromo('MARKETAK50');
      expect(vm.appliedPromo, isNotNull);
      final withDiscount = vm.summary.totalPiasters;

      await vm.placeOrder();

      expect(vm.placementFailed, isTrue);
      expect(vm.placementFailureCode, code);
      expect(vm.appliedPromo, isNull);
      expect(vm.summary.discountPiasters, 0);
      expect(vm.summary.totalPiasters!, greaterThan(withDiscount!));
      // the promo field shows the code was rejected, not only the line
      // under Place order
      expect(vm.promoInvalid, isTrue);
      // the cart itself is untouched: the customer only lost the code
      expect(vm.isEmpty, isFalse);
      vm.dispose();
    });
  }

  test(
    'a refusal that is not about the promo keeps the code applied',
    () async {
      final vm = await _viewModel('place_order:vendor_closed');
      await vm.applyPromo('MARKETAK50');
      expect(vm.appliedPromo, isNotNull);

      await vm.placeOrder();

      expect(vm.placementFailed, isTrue);
      expect(vm.appliedPromo, isNotNull);
      expect(vm.promoInvalid, isFalse);
      vm.dispose();
    },
  );
}
