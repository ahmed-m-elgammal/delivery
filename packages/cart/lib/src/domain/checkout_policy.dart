/// The backend's checkout policy as the app reads it at start.
///
/// There is no promise in here any more. The free-cancel promise is the shop's
/// answer - an order is cancellable until a shop accepts it (0363) - so the
/// cart prints the same line whether or not a setting was read, and neither
/// number below decides anything.
///
/// They stay because the app's startup read fills them
/// (app/lib/features/customer/checkout_policy.dart) and this patch does not
/// touch that lane. When that read goes, this file goes with it.
class CheckoutPolicy {
  const CheckoutPolicy({
    this.cancelWindowMinutes,
    this.scheduledFreeCancelMinutes,
  });

  /// Nothing read. Kept for the same reason as the fields: the startup read
  /// starts from it.
  static const CheckoutPolicy unknown = CheckoutPolicy();

  /// The dashboard setting `cancel_window_min`. The server still snapshots it
  /// into an order at placement (0035); the cart prints no number from it and
  /// no decision is taken from it (0363).
  final int? cancelWindowMinutes;

  /// The dashboard setting `scheduled_free_cancel_before_min` (0010, 0352). The
  /// same: read at start, printed nowhere, decides nothing (0363).
  final int? scheduledFreeCancelMinutes;
}
