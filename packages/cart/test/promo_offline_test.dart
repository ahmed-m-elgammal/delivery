import 'dart:ui' show Locale, Size;

import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_quote_fake.dart';
import 'cart_test_pump.dart';

/// A code typed while the phone is offline left the Apply button spinning for
/// good: the cart awaited the price with no catch, so the field and the button
/// stayed disabled and nothing was said.
class _ThrowingPromo implements PromoRepository {
  _ThrowingPromo(this.error);

  final Object error;

  @override
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) async => throw error;
}

Future<CartViewModel> _viewModel(PromoRepository promo) async {
  final cart = InMemoryCartRepository.fixture();
  final vm = CartViewModel(
    cartRepository: cart,
    promoRepository: promo,
    ordersRepository: InMemoryOrdersRepository(),
    quoteSource: FixtureQuoteSource(cart),
  );
  await pumpEventQueue();
  return vm;
}

void main() {
  setUpAll(loadBrandFonts);

  group('a code that never reached the server', () {
    test('the field stops spinning and says it could not check', () async {
      final vm = await _viewModel(_ThrowingPromo(StateError('offline')));

      await vm.applyPromo('SAVE10');

      expect(vm.promoApplying, isFalse, reason: 'Apply must not stay loading');
      expect(vm.promoInvalid, isTrue);
      expect(vm.promoRefusal, 'failed');
      vm.dispose();
    });

    test('a code the cart has no price for is not silently dropped', () async {
      // a build with no backend cannot price, so nothing can check the code
      final cart = InMemoryCartRepository.fixture();
      final vm = CartViewModel(
        cartRepository: cart,
        promoRepository: _ThrowingPromo(StateError('offline')),
        ordersRepository: InMemoryOrdersRepository(),
      );
      await pumpEventQueue();

      await vm.applyPromo('SAVE10');

      // nothing was sent, so nothing is wrong with the code, and the screen
      // says why Apply is not available
      expect(vm.promoApplying, isFalse);
      expect(vm.promoInvalid, isFalse);
      vm.dispose();
    });
  });

  testWidgets('the field says the check failed instead of spinning', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
      promoRepository: _ThrowingPromo(StateError('offline')),
      promoCode: 'SAVE10',
    );
    await tester.pumpAndSettle();
    await walkToPayment(tester, const Locale('en'));

    expect(
      find.text('We couldn\'t check that code just now. Try again in a moment.'),
      findsOneWidget,
    );
    expect(find.text('Apply'), findsOneWidget);
  });

  testWidgets('Apply says why it is not available before there is a price', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
      unpriced: true,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(
      find.text('A code is checked once your order has a price.'),
      findsOneWidget,
    );
  });
}
