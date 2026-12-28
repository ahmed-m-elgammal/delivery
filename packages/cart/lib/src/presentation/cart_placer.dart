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
  });

  /// The orders seam placement writes through.
  final OrdersRepository orders;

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
  int? _serverTotal;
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

  /// The server's own total when the refusal carried one (0366), so the screen
  /// can name the number the order is now priced at. Null otherwise.
  int? get serverTotalPiasters => _serverTotal;

  /// True when the tap found a total the customer never saw: the order was not
  /// placed, and the screen says the new number and asks again.
  bool get totalMoved => _failureCode == OrderFailure.totalMoved;

  /// Nothing was placed because the total moved between the quote and the tap.
  /// Said through the same failure line as a refusal, so there is one place a
  /// customer reads what happened at the button.
  void noteTotalMoved({int? serverTotalPiasters}) {
    _failed = true;
    _failureCode = OrderFailure.totalMoved;
    _serverTotal = serverTotalPiasters;
    onChanged();
  }

  /// The cart this refusal was about is gone: forget it.
  ///
  /// A refusal is about one attempt at one cart. Left standing, it came back as
  /// the failure line over the next cart the customer built - a shop's refusal
  /// shown above Place order for an order nobody tried to place (QA, 28 Dec).
  void clearFailure() {
    if (!_failed && _failureCode == null) return;
    _failed = false;
    _failureCode = null;
    _serverTotal = null;
    onChanged();
  }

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
    required Future<int?> Function(int? shown) requote,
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
    final shown = total;
    if (_placing || refreshing || readingQuote || empty || shown == null) {
      return;
    }
    // the quote in hand was taken when the cart last changed, and a price or a
    // fee can move while it sits open: the tap prices the cart again and the
    // comparison happens here, so the number on the button is the one sent
    final priced = await requote(shown);
    if (priced == null || priced != shown) {
      // nothing is sent: the customer reads the new number and taps again
      _failed = true;
      _failureCode = OrderFailure.totalMoved;
      _serverTotal = priced;
      onChanged();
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
    _serverTotal = null;
    onChanged();
    try {
      _placed = await orders.placeOrder(order);
      _placedQuotedTotal = order.totalPiasters;
      onPlaced();
    } on OrderFailure catch (failure) {
      _failed = true;
      _failureCode = failure.code;
      _serverTotal = failure.serverTotalPiasters;
      onRefused(failure.code);
    } on Object {
      _failed = true;
    }
    _placing = false;
    onChanged();
  }
}
