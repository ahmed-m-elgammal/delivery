import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

import 'checkout_schedule.dart';

/// The times a bag can be ordered for (0354) and the one the customer chose
/// (0352), with the three things that only exist to answer them: who serves the
/// times, the clock a chosen time is judged by, and the cart the chosen time is
/// kept in between launches.
///
/// One clock, given once. The sheet draws the time under its wheel from the
/// clock it is handed and decides whether a tap is legal from the clock the
/// schedule reads; when those were two different clocks the pictures said 18:07
/// while the taps were refused for being in the past, and three frames came out
/// as one picture (27 Dec). Passing a single clock in here is what makes that
/// impossible rather than unlikely.
class CheckoutScheduling {
  CheckoutScheduling({
    required ScheduleSlotSource? source,
    required VoidCallback onChanged,
    required DateTime Function() clock,
    CartRepository? cart,
  }) : _cart = cart,
       schedule = CheckoutSchedule(
         source: source,
         onChanged: onChanged,
         clock: clock,
       ) {
    _saved = cart?.savedSlot;
    schedule.addListener(_persist);
    // the time the last launch saved comes back with the cart, and is judged by
    // the same rule a tap is: the repository has no clock, so it only hands the
    // time up and this is where it is decided whether it is still a time
    // Silently: the object that owns this one has not finished building, and a
    // notification here used to reach a listener reading a field that did not
    // exist yet. [restoredOnStart] is how the owner knows to say it once.
    restoredOnStart = schedule.restore(_saved, notify: false);
    // the work the notification used to do: a time dropped for being in the
    // past is cleared from the store here, so it is not judged again on every
    // launch
    if (restoredOnStart) _persist();
  }

  /// True when a saved time came back with the cart (or was dropped for being
  /// in the past), so the owner can emit once after building.
  late final bool restoredOnStart;

  /// Where the chosen time is kept with the lines, or null on a build with no
  /// store behind the cart.
  final CartRepository? _cart;

  /// The time the device holds, so an unchanged one is not written again on
  /// every redraw.
  DateTime? _saved;

  /// The chosen time moved, or the cart was spent: write it beside the lines,
  /// so a restart between choosing 19:00 and placing the order cannot turn a
  /// scheduled order into an immediate one.
  void _persist() {
    final slot = schedule.slot;
    if (slot == _saved) return;
    _saved = slot;
    final cart = _cart;
    if (cart != null) unawaited(cart.saveSlot(slot));
  }

  /// The picker's state: the times on offer, the chosen one, and whether the
  /// last read of them worked.
  final CheckoutSchedule schedule;

  /// The chosen time, or null for an order placed for now.
  DateTime? get slot => schedule.slot;

  /// Asks the server which times these shops can be ordered for. Called when
  /// the picker opens, so a list drawn an hour ago is not drawn again.
  Future<void> load(List<CartVendorPart> parts) =>
      schedule.load([for (final part in parts) part.vendor.id]);

  /// The picker's one write; a time that is not after the clock is not a time.
  void setSlot(DateTime? slot) => schedule.set(slot);

  /// A placed order spends its slot: the next cart must not inherit it.
  void clear() {
    // the device's copy goes with it, and the record of what the device holds
    // goes too: leaving it at the cleared time made the next pick of the same
    // time look unchanged, so it was never written and a restart lost it
    _saved = null;
    schedule.clear();
  }

  void dispose() => schedule.dispose();
}
