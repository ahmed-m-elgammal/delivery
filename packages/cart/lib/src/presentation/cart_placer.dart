import 'package:flutter/foundation.dart';

import 'package:orders/orders.dart';

/// The placement half of checkout: the one place that asks the orders feature to
/// create the order, and the state the screen renders around that.
///
/// It lives here rather than in the view model so what gets sent (the address,
/// the note, the code, the key) reads in one place, and so the view model stays
/// about the cart.
class CheckoutPlacement {
  CheckoutPlacement({
    required this.orders,
    required this.onChanged,
    required this.onPlaced,
    required this.onRefused,
    this.balance,
    this.useBalance = false,
  });

  /// The orders seam placement writes through.
  final OrdersRepository orders;

  /// The balance seam, when this build has one: the same orders repository
  /// seen through [BalanceOrderPlacement]. Null on a build with no backend.
  final BalanceOrderPlacement? balance;

  /// True when the customer picked his balance at checkout. Ignored when
  /// [balance] is null, so a build without one simply places a cash order.
  bool useBalance;

  /// Told when the state moved, so the screen redraws.
  final VoidCallback onChanged;

  /// The order exists: the cart is spent, and the caller clears it.
  final VoidCallback onPlaced;

  /// The server refused with [failureCode]; the caller says what to do about
  /// that particular refusal.
  final void Function(String code) onRefused;

  bool _placing = false;
  bool _failed = false;
  String? _failureCode;
  ActiveOrderSummary? _placed;

  /// The total checkout showed when the order was sent, kept so the success
  /// state can say out loud when the server's own total differs from it.
  int? _placedQuotedTotal;

  /// True while the order is being placed; the view shows Place order loading.
  bool get placing => _placing;

  /// True when the last placement attempt failed; the view shows an inline
  /// error and the button stays usable (B23).
  bool get failed => _failed;

  /// The backend's own code when the last placement was refused, so the view
  /// can say what actually went wrong (`place_order:vendor_closed`, and so on)
  /// instead of one generic line. Null when nothing was refused.
  String? get failureCode => _failureCode;

  /// The just-placed order, or null before placement; the view swaps to the
  /// success state (the tracking screen is a later slice, tasks 5.12).
  ActiveOrderSummary? get placed => _placed;

  /// What the customer saw before placing; null before an order exists.
  int? get placedQuotedTotal => _placedQuotedTotal;

  /// True when the order could not be placed because the customer has no
  /// delivery address yet: the view then offers the address screen instead of
  /// dead-ending on an error line.
  bool get needsAddress => _failureCode == OrderFailure.noAddress;

  /// True when the order could not be placed because the profile is not ready:
  /// no stored address, or no users row / name and phone (0039). The view then
  /// opens the complete-profile gate instead of dead-ending on an error line.
  bool get needsProfile =>
      _failureCode == OrderFailure.missingProfile ||
      _failureCode == OrderFailure.noAddress;

  /// The whole Place order gesture: the guards that keep a cart from being
  /// sent twice, sent while the menu or the price is being re-read, or sent
  /// without a total the server agreed to; the placement itself; and the menu
  /// re-read that follows a refusal meaning the menu moved. [order] is built
  /// only once those guards pass, so the caller can build it lazily.
  Future<void> checkout({
    required PlacedOrder Function(int totalPiasters) order,
    required bool empty,
    required bool refreshing,
    required bool readingQuote,
    required int? total,
    required Future<void> Function() onMenuMoved,
    required bool Function(String? code) movesMenu,
  }) async {
    // the guarded total is a local, handed to the builder: a caller then has
    // no way to read a nullable total where a number is required, so an await
    // added here later cannot turn a guard into a crash
    final priced = total;
    if (_placing || refreshing || readingQuote || empty || priced == null) {
      return;
    }
    await place(order(priced));
    if (movesMenu(_failureCode)) await onMenuMoved();
  }

  /// Places one order and keeps the outcome. A second tap while a placement is
  /// in flight, or after one landed, is ignored.
  Future<void> place(PlacedOrder order) async {
    if (_placing || _placed != null) return;
    _placing = true;
    _failed = false;
    _failureCode = null;
    onChanged();
    try {
      // paid from the balance: one call that places and pays in the same
      // transaction, so a balance that does not cover the order leaves no
      // order behind for someone to cancel by hand
      _placed = useBalance && balance != null
          ? await balance!.placeOrderFromBalance(order)
          : await orders.placeOrder(order);
      _placedQuotedTotal = order.totalPiasters;
      onPlaced();
    } on OrderFailure catch (failure) {
      _failed = true;
      _failureCode = failure.code;
      onRefused(failure.code);
    } on Object {
      _failed = true;
    }
    _placing = false;
    onChanged();
  }
}
