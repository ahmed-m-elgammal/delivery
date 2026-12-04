import 'package:flutter/foundation.dart';

import '../domain/order.dart';
import '../domain/order_placement.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_data.dart';
import '../domain/orders_repository.dart';
import 'orders_gateway.dart';
import 'orders_mapper.dart';

/// The orders feature on the backend: the list and the tracking read, placing
/// and cancelling through [OrderPlacement]. RLS limits every read to the
/// customer's own orders, so nothing here filters by user id itself.
class SupabaseOrdersRepository implements OrdersRepository {
  SupabaseOrdersRepository(this._gateway, this._placement);

  final OrdersGateway _gateway;
  final OrderPlacement _placement;

  /// Bumped after a placement or a cancel, which is what the orders view model
  /// refetches on. Realtime on the live order is the next step; until then a
  /// status change made by the vendor shows on the next fetch.
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() async {
    final orders = await _gateway.orders();
    final steps = await _gateway.statusSteps();
    return OrdersMapper.ordersData(orders, steps);
  }

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async {
    final id = await _placement.placeOrder(
      PlaceOrderRequest(lines: order.lines, promoCode: order.promoCode),
    );
    _revision.value++;
    final row = await _gateway.order(id);
    if (row != null) return OrdersMapper.activeOrder(row);
    // the order was created but the read came back empty: show it as placed
    // rather than pretending to know more
    return ActiveOrderSummary(
      displayId: id.split('-').first,
      statusCode: 'placed',
      vendorCount: order.vendorCount,
      itemCount: order.itemCount,
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: order.totalPiasters,
    );
  }

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async {
    final orders = await _gateway.orders();
    final steps = await _gateway.statusSteps();
    final data = OrdersMapper.ordersData(orders, steps);
    final active = data.activeOrder;
    if (active == null) return null;
    // the list read carries the parts; the tracking read adds the events
    for (final order in orders) {
      if (OrdersMapper.displayId(order) == active.displayId) {
        final detail = await _gateway.order(order['id'] as String);
        if (detail == null) return null;
        final settings = await _gateway.publicSettings(const [
          'cancel_window_min',
          'help_whatsapp_number',
        ]);
        return OrdersMapper.tracking(
          detail,
          steps,
          cancelWindowMin:
              (settings['cancel_window_min'] as num?)?.toInt() ?? 5,
          helpWhatsappNumber: settings['help_whatsapp_number'] as String?,
        );
      }
    }
    return null;
  }

  @override
  Future<void> cancelOrder() async {
    final orders = await _gateway.orders();
    final steps = await _gateway.statusSteps();
    final active = OrdersMapper.ordersData(orders, steps).activeOrder;
    if (active == null) {
      throw const OrderFailure('cancel_order:order_not_found');
    }
    for (final order in orders) {
      if (OrdersMapper.displayId(order) == active.displayId) {
        await _placement.cancelOrder(order['id'] as String);
        _revision.value++;
        return;
      }
    }
    throw const OrderFailure('cancel_order:order_not_found');
  }
}
