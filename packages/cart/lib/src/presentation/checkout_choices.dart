import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'cart_promo.dart';
import 'cart_promo_flow.dart';
import 'checkout_note.dart';
import 'checkout_schedule.dart';
import 'checkout_scheduling.dart';

/// What the customer chose that travels with the order and is not the cart
/// itself: the code, the words and the time.
///
/// Its own object because the view model is at the file-size cap, and because
/// the three share one rule: each is priced or judged against the cart as it
/// stands, so a cart that moves re-prices the code and re-opens the times.
class CheckoutChoices {
  CheckoutChoices({
    required PromoRepository promoRepository,
    required CartRepository cart,
    required ScheduleSlotSource? scheduleSource,
    required DateTime Function() clock,
    required List<CartVendorPart> Function() parts,
    required int? Function() deliveryFee,
    required VoidCallback onChanged,
  }) : promo = CartPromo(repository: promoRepository, onChanged: onChanged) {
    promoFlow = CartPromoFlow(
      promo: promo,
      parts: parts,
      deliveryFee: deliveryFee,
    );
    scheduling = CheckoutScheduling(
      source: scheduleSource,
      onChanged: onChanged,
      clock: clock,
      // the chosen time is kept with the cart, so a restart cannot lose it
      cart: cart,
    );
  }

  /// The code applied to the cart, priced by the backend.
  final CartPromo promo;

  /// The code side: pricing, and the code that waits for a quote.
  late final CartPromoFlow promoFlow;

  /// The times this bag can be ordered for (0354), the one chosen (0352), and
  /// the single clock both are judged by.
  late final CheckoutScheduling scheduling;

  /// The special request as the customer types it; the order carries it.
  final note = CheckoutNote();

  /// The cart, the fee or the address moved: the applied code is priced again,
  /// so the discount the customer reads is the one place_order will charge.
  void reprice() => promoFlow.reprice();

  /// A quote landed, so a code that arrived before it can be priced now.
  void onQuote() => promoFlow.onQuote();

  /// True when a saved delivery time came back with the cart, so the owner
  /// emits once after it has finished building itself.
  bool get restoredSlot => scheduling.restoredOnStart;

  /// The backend's discount for the applied code, in integer piasters.
  int get discount => promo.applied?.discountTotalPiasters ?? 0;

  void dispose() => scheduling.dispose();

  CheckoutSchedule get schedule => scheduling.schedule;
  DateTime? get slot => scheduling.slot;
  void setSlot(DateTime? slot) => scheduling.setSlot(slot);
  Future<void> loadSlots(List<CartVendorPart> parts) => scheduling.load(parts);
}
