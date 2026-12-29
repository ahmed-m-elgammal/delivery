import 'dart:ui' show Locale, Size;

import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_quote_fake.dart';
import 'cart_test_pump.dart';

/// The Apply button on the cart answered six different backend refusals with
/// "This code doesn't work. Check it and try again.": the reply's reason was
/// dropped on the way in.
///
/// These are the lines the field shows now, one per reason, and the honest
/// generic one for a reason the app does not know.
class _RefusingPromo implements PromoRepository {
  _RefusingPromo(this.reason);

  final String reason;

  @override
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) async => PromoAnswer.refused(reason);
}

Future<void> _apply(
  WidgetTester tester,
  String reason, {
  Locale locale = const Locale('en'),
}) async {
  await pumpCart(
    tester,
    locale,
    empty: false,
    size: const Size(1170, 2532),
    promoRepository: _RefusingPromo(reason),
    promoCode: 'SAVE10',
  );
  await tester.pumpAndSettle();
  // the code field is on the payment step, the third one
  await walkToPayment(tester, locale);
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a code that does not exist says so', (tester) async {
    await _apply(tester, 'not_found');

    expect(
      find.text('That code doesn\'t exist. Check it and try again.'),
      findsOneWidget,
    );
    expect(find.text('This code doesn\'t work. Check it and try again.'), findsNothing);
  });

  testWidgets('a code outside its dates says it is not valid now', (
    tester,
  ) async {
    await _apply(tester, 'not_in_period');

    expect(find.text('That code isn\'t valid right now.'), findsOneWidget);
  });

  testWidgets('a single-use code already used says so', (tester) async {
    await _apply(tester, 'already_used');

    expect(find.text('You\'ve already used this code.'), findsOneWidget);
  });

  testWidgets('a code used up by everyone says so', (tester) async {
    await _apply(tester, 'exhausted');

    expect(find.text('That code has been used up.'), findsOneWidget);
  });

  testWidgets('a signed-out customer is told to sign in', (tester) async {
    await _apply(tester, 'not_signed_in');

    expect(find.text('Sign in again to use a code.'), findsOneWidget);
  });

  testWidgets('a refusal with no sentence of its own keeps the honest one', (
    tester,
  ) async {
    await _apply(tester, 'invalid');

    expect(
      find.text('This code doesn\'t work. Check it and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('a reason the app does not know keeps the honest one', (
    tester,
  ) async {
    await _apply(tester, 'brand_new_reason');

    expect(
      find.text('This code doesn\'t work. Check it and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the Arabic cart says the reason in Arabic', (tester) async {
    await _apply(tester, 'already_used', locale: const Locale('ar'));

    expect(find.text('انت استخدمت الكود ده قبل كده.'), findsOneWidget);
  });

  test('the cart keeps the reason the backend gave', () async {
    final cart = InMemoryCartRepository.fixture();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: _RefusingPromo('already_used'),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: FixtureQuoteSource(cart),
    );
    await pumpEventQueue();

    await vm.applyPromo('SAVE10');

    expect(vm.promoInvalid, isTrue);
    expect(vm.promoRefusal, 'already_used');
    vm.dispose();
  });
}
