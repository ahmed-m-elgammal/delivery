import 'order.dart';

/// Placing an order and paying it from the customer's balance in one call
/// (0286).
///
/// Its own interface rather than a method on [OrdersRepository] on purpose: a
/// repository that cannot pay from the balance (every test fake, a build with
/// no backend) must not have to pretend it can. Checkout asks whether the seam
/// it holds implements this, and falls back to cash when it does not.
abstract interface class BalanceOrderPlacement {
  /// Places the order and takes its total from the balance in one transaction.
  /// A balance that does not cover it raises OrderFailure and leaves no order.
  Future<ActiveOrderSummary> placeOrderFromBalance(PlacedOrder order);
}
