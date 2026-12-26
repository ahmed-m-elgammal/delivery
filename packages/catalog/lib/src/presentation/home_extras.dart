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
    try {
      final data = await orders.fetchOrders();
      if (_disposed) return;
      _activeOrder = data.activeOrder;
      _lastOrder = lastFrom(data.pastOrders);
      _ordersRead = true;
      onChanged();
    } on Object {
      // the order cards are a convenience: a read that failed shows none
    }
  }

  void dispose() {
    _disposed = true;
    cart?.cart.removeListener(_onCartChanged);
  }

  void _onCartChanged() {
    final cart = this.cart;
    if (cart == null || _disposed) return;
    _cartItemCount = cart.cart.value.itemCount;
    onChanged();
  }

  /// The card the home draws for a returning customer, from the newest past
  /// order the orders module sent.
  static LastOrderSummary? lastFrom(List<PastOrderSummary> past) {
    if (past.isEmpty) return null;
    final order = past.first;
    return LastOrderSummary(
      vendorNameEn: order.vendorNameEn,
      vendorNameAr: order.vendorNameAr,
      itemCount: order.itemCount,
      totalPiasters: order.totalPiasters,
      deliveredOn: order.date,
    );
  }
}
