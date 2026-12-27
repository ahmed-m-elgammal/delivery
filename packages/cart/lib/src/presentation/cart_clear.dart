import 'package:catalog/catalog.dart';

import 'cart_placer.dart';
import 'cart_promo.dart';
import 'cart_refresher.dart';
import 'checkout_note.dart';
import 'checkout_scheduling.dart';

/// Emptying the cart: the lines, the code, the note, the time the next shop
/// would inherit, and the copy on the device.
///
/// Its own object because a clear has three things to get right that nothing
/// else on the screen touches - it must not run while place_order is on the
/// wire, a code that arrived before the cart had a price must not outlive it,
/// and a write that could not reach the device has to be visible rather than
/// silent (review, 27 Dec) - and the view model is at the file-size cap.
class CartClear {
  CartClear({
    required this.cart,
    required this.promo,
    required this.note,
    required this.scheduling,
    required this.refresher,
    required this.placement,
  });

  final CartRepository cart;
  final CartPromo promo;
  final CheckoutNote note;
  final CheckoutScheduling scheduling;
  final CartRefresher refresher;

  /// Where the last refusal lives; a refusal about a spent cart goes with it.
  final CheckoutPlacement placement;

  /// True when the last write of the cart to this phone failed: the lines are
  /// gone from the screen but the device still holds a copy, which is the one
  /// outcome the clear exists to prevent.
  bool get storeWriteFailed => cart.storeFailure.value != null;

  /// Writes this cart to the device again after a failed write.
  ///
  /// It must not clear: the notice is drawn over the full cart too, so a
  /// retry that emptied the cart would take three items off the screen with no
  /// question asked.
  void retryStoreWrite() => cart.saveNow();

  /// Empties everything. The caller decides whether a clear is allowed at all.
  void clear() {
    placement.clearFailure();
    promo.clear();
    note.clear();
    scheduling.clear();
    refresher.clear();
    cart.clear();
  }
}
