/// Live updates on the customer's own order (Ali, 52847765: live updates
/// come from Realtime subscriptions, never polling).
library;

/// One open subscription. Cancelling stops listening; the tracking screen
/// cancels it when it closes, so the app never holds a channel open for a
/// screen the customer has left.
abstract interface class OrderLiveSubscription {
  Future<void> cancel();
}

/// A source that can tell the app when the customer's live order changes.
/// Implementations subscribe to that one order only: the row is already
/// limited to its owner by RLS, and the channel filters on the order's id,
/// so the app never opens a subscription the customer has no policy for.
abstract interface class OrderLiveUpdates {
  /// Starts listening to [orderId]. [onChange] runs on every change.
  Future<OrderLiveSubscription> watch({
    required String orderId,
    required void Function() onChange,
  });
}

/// A repository that can push live changes on the customer's live order.
/// The tracking view model watches only when its repository supports it, so
/// the fakes and the tests need no subscription at all.
abstract interface class LiveOrderSource {
  /// Subscribes to the current in-flight order, or returns null when nothing
  /// is live. The caller cancels the subscription when the screen closes.
  Future<OrderLiveSubscription?> watchActiveOrder(void Function() onChange);
}
