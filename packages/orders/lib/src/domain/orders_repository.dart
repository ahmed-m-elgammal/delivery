import 'package:flutter/foundation.dart';

import 'order.dart';
import 'order_tracking.dart';
import 'orders_data.dart';

/// How the orders feature loads its data. The Supabase-backed
/// implementation lands with the orders data backlog item; the screen
/// depends only on this interface (MVVM audit A1 extraction).
abstract interface class OrdersRepository {
  Future<OrdersData> fetchOrders();

  /// Bumps whenever the orders change (pre-backend: after a
  /// placement; later: the Supabase Realtime subscription, Ali
  /// 52847765). The orders view model refetches on every bump, so a
  /// just-placed order shows even when the tab's state survived in
  /// the home IndexedStack.
  ValueListenable<int> get revision;

  /// Places the checkout draft and returns the new in-flight order,
  /// which replaces any current one (rules-v1 section 4: one order,
  /// one part per vendor). The Supabase-backed implementation lands
  /// with the orders data backlog item.
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order);

  /// The live tracking detail of the current in-flight order (tasks
  /// 5.12). Null when nothing is live.
  Future<OrderTrackingDetail?> fetchActiveOrderTracking();

  /// Cancels the whole in-flight order (rules-v1 6.1: no partial
  /// cancel). The caller checks OrderTrackingDetail.cancelAvailable
  /// first; the backend re-checks the window and acceptance.
  Future<void> cancelOrder();
}
