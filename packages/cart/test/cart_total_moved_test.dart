import 'package:cart/cart.dart';
import 'package:cart/src/presentation/checkout_failure_text.dart';
import 'package:cart/l10n/cart_localizations_en.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// A quote source that prices the cart the way `quote_cart` does, and lets a
/// test move the number while the cart sits open: [itemDelta] on the first
/// line's unit price, [feeDelta] on the delivery fee. Both start at zero, so a
/// quote that has not moved answers exactly what the cart holds.
class _MovingQuote implements CartQuoteSource {
  _MovingQuote(this.repository)
    : _base = {
        for (final part in repository.parts.value)
          for (final line in part.lines) line.product.id: line.unitPricePiasters,
      },
      _baseFee = repository.parts.value.fold<int>(
        0,
        (sum, part) => sum + part.vendor.deliveryFeePiasters,
      );

  final CartRepository repository;

  /// The menu's prices when the cart opened. The quote answers from these, not
  /// from the cart's live copy, because that is what the server does: a moved
  /// price stays moved, it does not chase the cart.
  final Map<String, int> _base;
  final int _baseFee;
  int itemDelta = 0;
  int feeDelta = 0;
  int calls = 0;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) {
    calls++;
    final parts = repository.parts.value;
    final byVariant = <String, CartLine>{
      for (final part in parts)
        for (final line in part.lines) line.product.id: line,
    };
    final quoted = <CartQuoteLine>[];
    var first = true;
    for (final line in lines) {
      final cartLine = byVariant[line.variantId];
      final unit = (_base[line.variantId] ?? 0) + (first ? itemDelta : 0);
      first = false;
      quoted.add(
        CartQuoteLine(
          variantId: line.variantId,
          unitPricePiasters: unit,
          lineTotalPiasters: unit * line.quantity,
          quantity: line.quantity,
          optionIds: line.optionIds,
          nameEn: cartLine?.product.nameEn,
          nameAr: cartLine?.product.nameAr,
        ),
      );
    }
    final items = quoted.fold<int>(0, (sum, l) => sum + l.lineTotalPiasters);
    final fee = fulfilment == Fulfilment.pickup ? 0 : _baseFee + feeDelta;
    // synchronous, so a test sees the price it set up rather than racing it
    return SynchronousFuture(
      CartQuote(
        itemsTotalPiasters: items,
        deliveryFeePiasters: fee,
        totalPiasters: items + fee,
        mode: 'flat',
        lines: quoted,
      ),
    );
  }
}

/// The server refusing because it priced the order differently from the total
/// the customer saw (0366), carrying the total it computed.
class _MovedOrders extends InMemoryOrdersRepository {
  _MovedOrders(this.serverTotalPiasters);

  final int serverTotalPiasters;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw OrderFailure(
        OrderFailure.totalMoved,
        serverTotalPiasters: serverTotalPiasters,
      );
}

Future<CartViewModel> _viewModel({
  required CartRepository cart,
  required _MovingQuote quote,
  required InMemoryOrdersRepository orders,
}) async {
  final vm = CartViewModel(
    cartRepository: cart,
    promoRepository: const FakePromoRepository(),
    ordersRepository: orders,
    quoteSource: quote,
  );
  await pumpEventQueue();
  return vm;
}

void main() {
  late CartRepository cart;
  late _MovingQuote quote;
  late InMemoryOrdersRepository orders;
  late CartViewModel vm;

  Future<void> build({InMemoryOrdersRepository? withOrders}) async {
    cart = InMemoryCartRepository.fixture();
    quote = _MovingQuote(cart);
    orders = withOrders ?? InMemoryOrdersRepository();
    vm = await _viewModel(cart: cart, quote: quote, orders: orders);
  }

  test('a price that moved while the cart sat open is shown, not charged',
      () async {
    await build();
    final shown = vm.summary.totalPiasters;
    expect(shown, isNotNull);

    // an approved menu edit lands while the cart is open
    quote.itemDelta = 500;

    await vm.placeOrder();

    // nothing was sent
    expect(orders.lastPlacedOrder, isNull);
    expect(vm.placedOrder, isNull);
    // the customer is told, through the same line a refusal uses
    expect(vm.totalMoved, isTrue);
    expect(vm.placementFailed, isTrue);
    expect(vm.placementFailureCode, OrderFailure.totalMoved);
    // and the new number is the one on screen, so the button carries it
    expect(vm.summary.totalPiasters, shown! + 500);
    vm.dispose();
  });

  test('the second tap places at the new total, and sends it', () async {
    await build();
    quote.itemDelta = 500;
    await vm.placeOrder();
    // the customer reads the new number and taps again
    await pumpEventQueue();

    await vm.placeOrder();

    expect(vm.placedOrder, isNotNull);
    expect(orders.lastPlacedOrder, isNotNull);
    expect(orders.lastPlacedOrder!.totalPiasters, 11500);
  });

  test('a delivery fee that moved while the cart sat open is shown too',
      () async {
    await build();
    final shown = vm.summary.totalPiasters;

    // the vendor changes the fee, or an admin switches the fee mode
    quote.feeDelta = 300;

    await vm.placeOrder();

    expect(orders.lastPlacedOrder, isNull);
    expect(vm.totalMoved, isTrue);
    expect(vm.summary.totalPiasters, shown! + 300);
    vm.dispose();
  });

  test('an applied code is priced into the total that is sent', () async {
    await build();
    await vm.applyPromo('MARKETAK50');
    expect(vm.appliedPromo, isNotNull);
    final shown = vm.summary.totalPiasters;
    expect(shown, isNotNull);

    await vm.placeOrder();

    // the discount is part of the number the customer saw and the number the
    // server is asked to hold, so a code that prices against the fee cannot
    // leave the two disagreeing
    expect(orders.lastPlacedOrder, isNotNull);
    expect(orders.lastPlacedOrder!.totalPiasters, shown);
    expect(orders.lastPlacedOrder!.promoCode, 'MARKETAK50');
    vm.dispose();
  });

  test('the server refusing a moved total shows the new number, not a failure',
      () async {
    await build(withOrders: _MovedOrders(14500));

    await vm.placeOrder();

    expect(vm.placedOrder, isNull);
    expect(vm.totalMoved, isTrue);
    expect(vm.placementFailureCode, OrderFailure.totalMoved);
    // the line names the number the server sent, not a generic sentence
    expect(vm.serverTotalPiasters, 14500);
    final l10n = CartLocalizationsEn();
    final line = checkoutFailureText(
      l10n,
      code: vm.placementFailureCode,
      needsAddress: false,
      serverTotalPiasters: vm.serverTotalPiasters,
      lang: 'en',
    );
    expect(line, contains('145'));
    vm.dispose();
  });

  test('a cart that did not move places without a second tap', () async {
    await build();
    final shown = vm.summary.totalPiasters;

    await vm.placeOrder();

    expect(orders.lastPlacedOrder, isNotNull);
    expect(orders.lastPlacedOrder!.totalPiasters, shown);
    expect(vm.totalMoved, isFalse);
    vm.dispose();
  });
}
