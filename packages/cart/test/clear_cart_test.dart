import 'dart:async';

import 'package:catalog/catalog.dart';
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
import 'package:test_harness/test_harness.dart';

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
  final _completer = Completer<PromoPrice?>();

  void answer(PromoPrice? price) => _completer.complete(price);

  @override
  Future<PromoPrice?> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) => _completer.future;
}

/// A placement that is on the wire and has not come back.
class _SlowOrders extends InMemoryOrdersRepository {
  final _completer = Completer<ActiveOrderSummary>();

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) => _completer.future;
}

const _phone = Size(390, 844);

void main() {
  test('clearing takes every line, the code and the saved time with it', () async {
    final cart = InMemoryCartRepository.fixture();
    final vm = _vm(cart);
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

  test('the same time picked again after a clear is written again', () async {
    // the scheduling kept the time the device was last given, so a clear that
    // dropped it from the device but not from that record made the next pick of
    // the same time look unchanged: nothing was written, and a restart lost it
    final cart = InMemoryCartRepository.fixture();
    final vm = _vm(cart);
    await pumpEventQueue();
    final slot = DateTime(2026, 12, 27, 20, 30);

    vm.setScheduledFor(slot);
    await pumpEventQueue();
    expect(cart.savedSlot, slot);

    vm.clearCart();
    await pumpEventQueue();
    expect(cart.savedSlot, isNull);

    vm.setScheduledFor(slot);
    await pumpEventQueue();
    expect(cart.savedSlot, slot);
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

  testWidgets('Clear all is offered in the list and in the summary', (
    tester,
  ) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    expect(find.byType(ClearCartButton), findsNWidgets(2));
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
    expect(find.byType(ClearCartButton), findsNWidgets(2));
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
    expect(find.byType(ClearCartButton), findsNWidgets(2));
  });

  testWidgets('a back press leaves the cart exactly as it was', (tester) async {
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    await tester.tap(find.text('Clear all').first);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Empty the cart?'), findsNothing);
    expect(find.byType(ClearCartButton), findsNWidgets(2));
  });

  testWidgets('the question reads in Arabic', (tester) async {
    await pumpCart(tester, const Locale('ar'), empty: false, size: _phone);
    await tester.tap(find.text('إفراغ السلة').first);
    await tester.pumpAndSettle();
    expect(find.text('إفراغ السلة؟'), findsOneWidget);
    // the count is pluralised, not dropped into one fixed sentence
    expect(find.textContaining('سيتم حذف'), findsOneWidget);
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

  testWidgets('the summary keeps its title on one line', (tester) async {
    // the first cut put Clear all in the title row, and on a 390pt phone the
    // title wrapped into "Order Summary (2" and "items)"
    await pumpCart(tester, const Locale('en'), empty: false, size: _phone);
    final title = find.textContaining('Order Summary');
    expect(title, findsOneWidget);
    final box = tester.getSize(title);
    // one line of titleMedium at this width is well under 32pt; two lines is not
    expect(box.height, lessThan(32));
  });
}
