import 'package:cart/cart.dart';
import 'package:orders/orders.dart';

/// The free-cancel window the backend will honour, read once at start from the
/// dashboard setting `cancel_window_min` (public since 0018, snapshotted into
/// each order at placement).
///
/// The window is a setting, never a constant in the app (AGENTS.md rule 5), and
/// a failed read falls back to [CheckoutPolicy.unknown]: checkout then says
/// nothing about cancelling rather than promising a number the server would not
/// keep.
Future<CheckoutPolicy> readCheckoutPolicy(SupabaseOrdersGateway gateway) async {
  try {
    final settings = await gateway.publicSettings(const [
      'cancel_window_min',
      'scheduled_free_cancel_before_min',
    ]);
    final minutes = settings['cancel_window_min'];
    final forSlot = settings['scheduled_free_cancel_before_min'];
    if (minutes is num && minutes > 0) {
      return CheckoutPolicy(
        cancelWindowMinutes: minutes.toInt(),
        scheduledFreeCancelMinutes: forSlot is num && forSlot > 0
            ? forSlot.toInt()
            : null,
      );
    }
    return CheckoutPolicy.unknown;
  } on Exception {
    return CheckoutPolicy.unknown;
  }
}
