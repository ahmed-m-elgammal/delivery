import 'order.dart';

/// Everything the orders screen renders, in one fetch: the in-flight
/// order on top (null when nothing is live) and past orders below
/// (wireframe 6-orders).
class OrdersData {
  const OrdersData({required this.activeOrder, required this.pastOrders});

  final ActiveOrderSummary? activeOrder;
  final List<PastOrderSummary> pastOrders;
}
