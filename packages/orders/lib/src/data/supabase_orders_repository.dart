import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/cancel_refusal.dart';
import '../domain/order.dart';
import '../domain/order_estimate.dart';
import '../domain/order_live_updates.dart';
import '../domain/order_placement.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_data.dart';
import '../domain/orders_repository.dart';
import 'orders_diagnostics.dart';
import 'orders_gateway.dart';
import 'orders_mapper.dart';

/// The orders feature on the backend: the list and the tracking read, placing
/// and cancelling through [OrderPlacement]. RLS limits every read to the
/// customer's own orders, so nothing here filters by user id itself.
class SupabaseOrdersRepository implements OrdersRepository, LiveOrderSource {
  SupabaseOrdersRepository(this._gateway, this._placement, {this.live});

  final OrdersGateway _gateway;
  final OrderPlacement _placement;

  /// Realtime on the customer's own order; null when the app has no client
  /// (tests, previews). The tracking screen watches only when this is set.
  final OrderLiveUpdates? live;

  /// Bumped after a placement or a cancel, which is what the orders view model
  /// refetches on. A status change made by the vendor arrives through the
  /// live subscription the tracking screen holds (0038).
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
      PlaceOrderRequest(
        lines: order.lines,
        promoCode: order.promoCode,
        fulfilment: order.fulfilment,
        idempotencyKey: order.idempotencyKey,
        addressId: order.addressId,
        note: order.note,
        scheduledFor: order.scheduledFor,
        // what the customer saw on the button, sent so place_order can hold
        // that line (0366). It is the quote's total minus the code's discount,
        // which is the number the server itself computes.
        expectedTotalPiasters: order.totalPiasters,
      ),
    );
    _revision.value++;
    final row = await _gateway.order(id);
    if (row != null) return OrdersMapper.activeOrder(row);
    // the order was created but the read came back empty: show it as placed
    // rather than pretending to know more. The number is the pre-0134 shape of
    // this id, which the admin search still matches (0134), because the real
    // one lives on the row that could not be read. The total is left null on
    // purpose: order.totalPiasters is what the client asked for, not what the
    // server created, and printing it as the order's total would also make the
    // success state's changed-total comparison read equal when it is not. The
    // screen says the total is being confirmed instead.
    return ActiveOrderSummary(
      displayId: AppNumberFormat.legacyOrderCode(id),
      statusCode: 'placed',
      vendorCount: order.vendorCount,
      itemCount: order.itemCount,
      payment: PaymentMethod.cashOnDelivery,
    );
  }

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async {
    final order = await _activeOrderRow();
    if (order == null) return null;
    final steps = await _gateway.statusSteps();
    final detail = await _gateway.order(order['id'] as String);
    if (detail == null) return null;
    // the settings and the estimate go out together: the estimate is one more
    // answer in the same wait, not another round trip in front of the screen
    final settingsRead = _gateway.publicSettings(const [
      'cancel_window_min',
      'help_whatsapp_number',
    ]);
    final estimateRead = _estimate(order['id'] as String);
    final settings = await settingsRead;
    return OrdersMapper.tracking(
      detail,
      steps,
      cancelWindowMin: (settings['cancel_window_min'] as num?)?.toInt() ?? 5,
      helpWhatsappNumber: settings['help_whatsapp_number'] as String?,
      estimate: await estimateRead,
    );
  }

  /// The server's estimate, or nothing.
  ///
  /// An estimate that cannot be read must never take the tracking read with it:
  /// the order's status is the reason the screen exists, and a missing sentence
  /// is not an error. A build whose backend predates `order_estimate` (0220)
  /// simply has no estimate line, which is what it had before.
  ///
  /// Swallowed is not silent: the fault is reported so a backend that never got
  /// the migration, or an answer that is not the shape it should be, is visible
  /// to us and invisible to the customer.
  Future<OrderEstimate> _estimate(String orderId) async {
    try {
      return OrderEstimate.fromJson(await _gateway.orderEstimate(orderId));
    } on Object catch (error, stack) {
      OrdersDiagnostics.report(error, stack, 'order_estimate');
      return OrderEstimate.none;
    }
  }

  @override
  Future<OrderLiveSubscription?> watchActiveOrder(
    void Function() onChange,
  ) async {
    final live = this.live;
    if (live == null) return null;
    final order = await _activeOrderRow();
    if (order == null) return null;
    return live.watch(orderId: order['id'] as String, onChange: onChange);
  }

  /// The row of the customer's in-flight order, matched the same way the
  /// tracking read matches it: the backend's display id, never a guess.
  Future<Map<String, dynamic>?> _activeOrderRow() async {
    final orders = await _gateway.orders();
    final steps = await _gateway.statusSteps();
    final active = OrdersMapper.ordersData(orders, steps).activeOrder;
    if (active == null) return null;
    for (final order in orders) {
      if (OrdersMapper.displayId(order) == active.displayId) return order;
    }
    return null;
  }

  @override
  Future<void> cancelOrder() async {
    final order = await _activeOrderRow();
    if (order == null) {
      throw const OrderFailure('cancel_order:order_not_found');
    }
    try {
      await _placement.cancelOrder(order['id'] as String);
    } on OrderFailure catch (failure) {
      // the server's answer, translated once, here: the screen acts on which
      // refusal it was, and nothing above this line reads the server's text
      throw CancelRefused(_refusalOf(failure.code));
    }
    _revision.value++;
  }

  /// The server's cancel refusal in the set the screen can act on. Everything
  /// it does not name is [CancelRefusal.retry]: an answer we cannot explain to a
  /// customer is one we can only ask them to try again on.
  static CancelRefusal _refusalOf(String code) {
    final reason = code.contains(':') ? code.split(':').last : code;
    return switch (reason) {
      'vendor_accepted' => CancelRefusal.shopAccepted,
      'past_pickup' => CancelRefusal.withRider,
      _ => CancelRefusal.retry,
    };
  }
}
