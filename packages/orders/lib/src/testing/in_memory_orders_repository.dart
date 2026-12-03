import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/order.dart';
import '../domain/orders_data.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_repository.dart';
import 'tracking_fixtures.dart';

/// Composition-root and test fake for the orders feature (module rule:
/// fakes live in `<module>_testing.dart`). Seeded with the wireframe
/// 6-orders fixtures the catalog shell's fake used to serve, so the
/// orders tab renders the same content as before; placing an order
/// replaces the in-flight fixture (pre-backend, rules-v1 section 4).
class InMemoryOrdersRepository implements OrdersRepository {
  InMemoryOrdersRepository({this._now = DateTime.now});

  /// Clock for the Placed step time; tests pin it so goldens stay
  /// stable.
  final DateTime Function() _now;

  /// Next human-facing order number; the fixtures end at 1042, so
  /// placed orders count up from 1043 (decisions-log, 3 Dec).
  int _nextDisplayId = 1043;

  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  OrdersData _data = OrdersData(
    activeOrder: const ActiveOrderSummary(
      displayId: '1042',
      status: OrderStatus.onTheWay,
      vendorCount: 2,
      itemCount: 3,
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: 24125,
    ),
    pastOrders: [
      PastOrderSummary(
        vendorNameEn: 'Abu Tarek Restaurant',
        vendorNameAr: 'مطعم أبو طارق',
        date: DateTime(2025, 11, 28),
        itemCount: 2,
        totalPiasters: 9500,
      ),
      PastOrderSummary(
        vendorNameEn: 'Zaghloul Market',
        vendorNameAr: 'زغلول ماركت',
        date: DateTime(2025, 11, 21),
        itemCount: 5,
        totalPiasters: 24000,
      ),
      PastOrderSummary(
        vendorNameEn: 'Nour Bakery',
        vendorNameAr: 'مخبز نور',
        date: DateTime(2025, 11, 14),
        itemCount: 3,
        totalPiasters: 6000,
        noteEn: '1 item was unavailable, refunded in cash',
        noteAr: 'منتج واحد كان مش متوفر، والفلوس اترجعت كاش',
      ),
      PastOrderSummary(
        vendorNameEn: 'Abu Tarek Restaurant',
        vendorNameAr: 'مطعم أبو طارق',
        date: DateTime(2025, 11, 9),
        itemCount: 2,
        totalPiasters: 9500,
      ),
      PastOrderSummary(
        vendorNameEn: 'Zaghloul Market',
        vendorNameAr: 'زغلول ماركت',
        date: DateTime(2025, 11, 2),
        itemCount: 4,
        totalPiasters: 18000,
      ),
    ],
  );

  @override
  Future<OrdersData> fetchOrders() =>
      Future.delayed(AppDuration.medium, () => _data);

  /// The last draft handed to placeOrder, so tests can assert what
  /// checkout sent end to end (reviewer N1 on PR #48).
  PlacedOrder? lastPlacedOrder;

  /// Tracking fixture mirroring wireframe 4-tracking (see
  /// tracking_fixtures.dart).
  OrderTrackingDetail? _tracking = wireframeTracking();

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() =>
      Future.delayed(AppDuration.medium, () => _tracking);

  @override
  Future<void> cancelOrder() {
    final tracking = _tracking;
    if (tracking != null) {
      _tracking = cancelledTracking(tracking, _now());
      _data = OrdersData(activeOrder: null, pastOrders: _data.pastOrders);
      _revision.value++;
    }
    return Future.delayed(AppDuration.medium);
  }

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    lastPlacedOrder = order;
    _tracking = placedTracking('$_nextDisplayId', order, _now());
    final placed = ActiveOrderSummary(
      displayId: '${_nextDisplayId++}',
      status: OrderStatus.preparing,
      vendorCount: order.vendorCount,
      itemCount: order.itemCount,
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: order.totalPiasters,
    );
    _data = OrdersData(activeOrder: placed, pastOrders: _data.pastOrders);
    _revision.value++;
    return Future.delayed(AppDuration.medium, () => placed);
  }
}
