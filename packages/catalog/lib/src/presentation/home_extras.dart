import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

import '../domain/cart_repository.dart';

/// The home's live extras: the cart badge and the two order cards.
///
/// They are not in the home read. The cart and the orders are other modules'
/// state, and the live repository cannot carry them - which is how the badge,
/// the active-order card and the last-order card came to be built, reviewed and
/// invisible on a real phone while the demo build showed them from fixtures.
///
/// Nothing here is in front of the first frame: the cart count is read straight
/// off the cart's own listenable (the cart is already on the phone, so there is
/// no round trip at all), and the orders are one read that starts after the
/// vendors are on screen and lands when it lands.
class HomeExtras {
  HomeExtras({required this.cart, required this.orders, required this.onChanged});

  /// The cart, for the badge. Null leaves the count to the home data.
  final CartRepository? cart;

  /// The customer's orders, for the two cards. Null leaves both to the home
  /// data.
  final OrdersRepository? orders;

  /// Called when any of this changes, so the home redraws with what it has.
  final VoidCallback onChanged;

  bool _started = false;
  bool _disposed = false;

  /// The orders read is one round trip on a screen that is already usable, so
  /// it is given a bound rather than the session.
  static const Duration _readTimeout = Duration(seconds: 8);

  int? _cartItemCount;
  bool _cartLive = false;

  ActiveOrderSummary? _activeOrder;
  LastOrderSummary? _lastOrder;
  bool _ordersRead = false;

  /// The badge count once the cart has been read; null means "not read yet",
  /// which leaves the home data's own number alone.
  int? get cartItemCount => _cartLive ? _cartItemCount : null;

  /// The live order, once the orders have been read. A read that happened and
  /// found nothing shows nothing, which is why [ordersRead] is separate.
  ActiveOrderSummary? get activeOrder => ordersRead ? _activeOrder : null;

  /// The returning customer's card, once the orders have been read.
  LastOrderSummary? get lastOrder => ordersRead ? _lastOrder : null;

  /// True once the orders read has answered, whether or not it found an order.
  bool get ordersRead => _ordersRead;

  /// Starts following the cart and reads the orders once. Safe to call twice.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final cart = this.cart;
    if (cart != null) {
      _cartItemCount = cart.cart.value.itemCount;
      _cartLive = true;
      cart.cart.addListener(_onCartChanged);
      onChanged();
    }
    final orders = this.orders;
    if (orders == null) return;
    // the home tab stays alive across tab switches, so a single read would
    // still show "nothing on its way" to a customer who ordered after it
    // opened, and a delivered order's card would stay up. The profile's
    // LastOrderDate listens to the same revision for the same reason.
    orders.revision.addListener(_onOrdersChanged);
    await _readOrders();
  }

  void dispose() {
    _disposed = true;
    cart?.cart.removeListener(_onCartChanged);
    orders?.revision.removeListener(_onOrdersChanged);
  }

  /// Pull to refresh: the customer asked for fresh data, so the cards are read
  /// again even though the read is not on a timer.
  Future<void> refreshOrders() => _readOrders();

  void _onOrdersChanged() {
    if (_disposed) return;
    unawaited(_readOrders());
  }

  /// One orders read. A read that fails or never answers leaves the cards as
  /// they were rather than leaving the home waiting on them.
  Future<void> _readOrders() async {
    final orders = this.orders;
    if (orders == null) return;
    try {
      final data = await orders.fetchOrders().timeout(_readTimeout);
      if (_disposed) return;
      _activeOrder = data.activeOrder;
      _lastOrder = lastFrom(data.pastOrders);
      _ordersRead = true;
      onChanged();
    } on TimeoutException {
      // a hung read must not leave the hero reserved forever: nothing is known
      // about the customer's orders, so no card is drawn
      if (_disposed) return;
      _activeOrder = null;
      _lastOrder = null;
      _ordersRead = true;
      onChanged();
    } on Object {
      // the order cards are a convenience: a read that failed shows none
    }
  }

  void _onCartChanged() {
    final cart = this.cart;
    if (cart == null || _disposed) return;
    _cartItemCount = cart.cart.value.itemCount;
    onChanged();
  }

  /// The card the home draws for a returning customer, from the newest past
  /// order the orders module sent.
  ///
  /// Newest by date, not first in the list: the order the backend sends them in
  /// is its own choice, and LastOrderDate._newest refuses the same assumption
  /// for the profile row. A list that arrives oldest-first would otherwise show
  /// the customer's first order as their last.
  static LastOrderSummary? lastFrom(List<PastOrderSummary> past) {
    if (past.isEmpty) return null;
    final order = past.reduce((a, b) => b.date.isAfter(a.date) ? b : a);
    return LastOrderSummary(
      vendorNameEn: order.vendorNameEn,
      vendorNameAr: order.vendorNameAr,
      itemCount: order.itemCount,
      totalPiasters: order.totalPiasters,
      deliveredOn: order.date,
    );
  }
}
