import 'dart:async';

import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/clear_cart_button.dart';
import 'package:cart/src/presentation/widgets/order_summary_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';
import 'cart_test_pump.dart';

/// Clear all (Ali, 27 Dec): six items and no way out but one at a time. The
/// button asks once, then everything goes together - the lines, the saved time
/// the next shop would inherit, the code, and the device copy the cart draws on
/// the next launch.
///
/// The review of the first cut found the holes these tests pin: a clear during
/// placement, a count that was never pluralised, a promo field left loading, a
/// saved time that could not be written again, a pending code that outlived the
/// cart, and a device write that failed in silence.
CartViewModel _vm(
  InMemoryCartRepository cart, {
  PromoRepository? promo,
  OrdersRepository? orders,
}) => CartViewModel(
  cartRepository: cart,
  promoRepository: promo ?? const FakePromoRepository(),
  ordersRepository: orders ?? InMemoryOrdersRepository(),
  quoteSource: FixtureQuoteSource(cart),
);

/// A code whose answer has not come back yet.
class _SlowPromo implements PromoRepository {
  final _completer = Completer<PromoAnswer>();

  void answer(PromoPrice? price) => _completer.complete(
    price == null
        ? const PromoAnswer.refused('invalid')
        : PromoAnswer.priced(price),
  );

  @override
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) => _completer.future;
}

/// A placement the shop refuses, so a failure line exists to outlive the cart.
class _RefusingOrders extends InMemoryOrdersRepository {
  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw const OrderFailure('place_order:vendor_closed');
}

/// A placement that is on the wire and has not come back.
class _SlowOrders extends InMemoryOrdersRepository {
  final _completer = Completer<ActiveOrderSummary>();

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) => _completer.future;
}

/// pumpCart takes physical pixels and the harness draws at 3x, so this is a
/// 390x844 phone - a logical 390x844 here would be a 130pt-wide screen, where
/// half the cart is off-view and nothing can be tapped.
const _phone = Size(1170, 2532);

void main() {
  test('clearing takes every line, the code, the note and the saved time', () async {
    final cart = InMemoryCartRepository.fixture();
    final vm = _vm(cart);
    await pumpEventQueue();
    expect(vm.isEmpty, isFalse);

    await cart.saveSlot(DateTime(2026, 12, 27, 20, 30));
    expect(cart.savedSlot, isNotNull);

    // the code and the note are what the clear also promises to take: without
    // them applied here the test asserted the lines and nothing else
    await vm.applyPromo(FakePromoRepository.deliveryCode);
    vm.setNote('Ring the bell');
    await pumpEventQueue();
    expect(vm.appliedPromo, isNotNull);
    expect(vm.note, 'Ring the bell');

    vm.clearCart();
    await pumpEventQueue();

    expect(vm.isEmpty, isTrue);
    expect(cart.parts.value, isEmpty);
    expect(cart.cart.value.itemCount, 0);
    // the next shop must not inherit the time this cart was for
    expect(cart.savedSlot, isNull);
    expect(vm.appliedPromo, isNull);
    expect(vm.note, isEmpty);
    vm.dispose();
  });

  test('an answer for a code the empty cart no longer has lowers the spinner', () async {
    final cart = InMemoryCartRepository.fixture();
    final promo = _SlowPromo();
    final vm = _vm(cart, promo: promo);
    await pumpEventQueue();

    final applying = vm.applyPromo('EID20');
    expect(vm.promoApplying, isTrue);

    vm.clearCart();
    promo.answer(null);
    await applying;
    // the answer comes back on a token the cleared cart no longer owns, so it
    // returns early: without the clear lowering the flag the field stays
    // loading for the rest of the screen
    expect(vm.promoApplying, isFalse);
    vm.dispose();
  });

  test('a refusal does not outlive the cart it was about', () async {
    // after a refusal and a Clear all, the failure line stayed set: the next
    // cart, from a different shop, showed the previous shop's refusal above
    // Place order for an order nobody had tried to place
    final cart = InMemoryCartRepository.fixture();
    final vm = _vm(cart, orders: _RefusingOrders());
    await pumpEventQueue();

    await vm.placeOrder();
    await pumpEventQueue();
    expect(vm.placementFailed, isTrue);
    expect(vm.placementFailureCode, isNotNull);

    vm.clearCart();
    await pumpEventQueue();
    expect(vm.placementFailed, isFalse);
    expect(vm.placementFailureCode, isNull);
    vm.dispose();
  });

  test('nothing clears while the order is being placed', () async {
    // an emptied cart in those seconds resets the key that protects a retry,
    // and the order may already exist on the server
    final cart = InMemoryCartRepository.fixture();
    final orders = _SlowOrders();
    final vm = _vm(cart, orders: orders);
    await pumpEventQueue();

    unawaited(vm.placeOrder());
    await pumpEventQueue();
    expect(vm.placing, isTrue);

    vm.clearCart();
    await pumpEventQueue();
    expect(vm.isEmpty, isFalse);
    vm.dispose();
  });

  testWidgets('Clear all is offered once, inside the summary', (tester) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    expect(find.byType(ClearCartButton), findsOneWidget);
  });

  testWidgets('Empty takes every line', (tester) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    await tester.tap(find.text('Clear all').first);
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsOneWidget);

    await tester.tap(find.text('Empty'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.byType(ClearCartButton), findsNothing);
  });

  testWidgets('Cancel leaves the cart exactly as it was', (tester) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    await tester.tap(find.text('Clear all').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsNothing);
    expect(find.text('Your cart is empty'), findsNothing);
    expect(find.byType(ClearCartButton), findsOneWidget);
  });

  testWidgets('a tap on the barrier leaves the cart exactly as it was', (
    tester,
  ) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    await tester.tap(find.text('Clear all').first);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsNothing);
    expect(find.byType(ClearCartButton), findsOneWidget);
  });

  testWidgets('a back press leaves the cart exactly as it was', (tester) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    await tester.tap(find.text('Clear all').first);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsNothing);
    expect(find.byType(ClearCartButton), findsOneWidget);
  });

  testWidgets('the question reads in Arabic', (tester) async {
    await pumpCart(tester, const Locale('ar'), empty: false, size: _phone);
    await tester.tap(find.text('إفراغ السلة').first);
    await tester.pumpAndSettle();
    expect(find.text('إفراغ السلة؟'), findsOneWidget);
    // the fixture holds two items, so this is the dual form: asserting the
    // whole sentence is what keeps a regression to a fixed "عنصر" from passing
    expect(find.text('سيتم حذف صنفين من السلة.'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
  });

  testWidgets('the summary button is dead while the order is being placed', (
    tester,
  ) async {
    var cleared = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: Scaffold(
          body: OrderSummaryCard(
            itemCount: 2,
            itemsTotalPiasters: 1000,
            deliveryPiasters: 500,
            discountPiasters: 0,
            totalPiasters: 1500,
            showDelivery: true,
            pricing: false,
            pricingFailed: false,
            onShowLines: () {},
            onRetry: () {},
            onClear: () => cleared++,
            canClear: false,
          ),
        ),
      ),
    );
    expect(
      tester.widget<ClearCartButton>(find.byType(ClearCartButton)).enabled,
      isFalse,
    );
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsNothing);
    expect(cleared, 0);
  });

  testWidgets('Clear all is not in the summary title row', (tester) async {
    // the first cut put it there and the title had to wrap around it on a 390pt
    // phone ("Order Summary (2" / "items)"). The card's own frame shows the
    // result; this pins the structure that made it happen.
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    final titleRow = find
        .ancestor(
          of: find.textContaining('Order Summary'),
          matching: find.byType(Row),
        )
        .first;
    expect(
      find.descendant(of: titleRow, matching: find.byType(ClearCartButton)),
      findsNothing,
    );
    expect(find.byType(ClearCartButton), findsOneWidget);
  });
}
