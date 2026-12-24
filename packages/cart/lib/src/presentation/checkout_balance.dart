import 'dart:async';

import 'package:flutter/foundation.dart';

import 'cart_placer.dart';

/// Paying from the customer's balance at checkout (0286), as its own decision.
///
/// Three questions, and they belong together rather than spread through the
/// cart's state: what does his balance hold, does it cover this order, and did
/// he choose it. The cart holds this object; the mixin below is the surface its
/// widgets read, so the screen did not change when the decision moved out.
class CheckoutBalance {
  CheckoutBalance({
    required this.placement,
    required this.onChanged,
    this.read,
  });

  /// Where the choice is written, because the placement is what pays.
  final CheckoutPlacement placement;

  /// Told when the figure arrived or the choice moved, so the screen redraws.
  final VoidCallback onChanged;

  /// The read the composition root supplied; null on a build that cannot read
  /// a balance, which is also what keeps the row off the screen.
  final Future<int?> Function()? read;

  int? _piasters;
  bool _use = false;
  bool _loaded = false;

  /// What the balance holds, or null while that is unknown: an option drawn
  /// before its number is known would be a guess.
  int? get piasters => _piasters;

  /// True when he picked the balance as the way to pay this order.
  bool get use => _use;

  /// Reads the figure once, when the checkout opens.
  Future<void> load() async {
    final source = read;
    if (source == null || _loaded) return;
    _loaded = true;
    try {
      _piasters = await source();
      onChanged();
    } on Object {
      // a balance we could not read is a method we do not offer; the customer
      // still has cash, so this is not worth an error line
    }
  }

  /// The balance can pay this order only when it covers the total the checkout
  /// is showing: offering it for less would be offering a refusal.
  bool covers(int? total) {
    final balance = _piasters;
    return balance != null && balance > 0 && total != null && balance >= total;
  }

  /// Picks the way to pay. Choosing the balance when it does not cover the
  /// order is ignored rather than remembered: the button must never send an
  /// order the server will refuse. Answers whether the choice moved.
  bool choose(bool value, {required int? total}) {
    final next = value && covers(total);
    if (_use == next) return false;
    _use = next;
    placement.useBalance = next;
    return true;
  }
}

/// What the checkout's widgets read about the balance: the same members the
/// view model carried before the split, so no screen changed.
mixin CheckoutBalanceSurface {
  /// The decision itself, created by [initCheckoutBalance].
  late final CheckoutBalance checkoutBalance;
  int? Function()? _checkoutTotal;
  VoidCallback? _checkoutChanged;

  void initCheckoutBalance({
    required CheckoutPlacement placement,
    required VoidCallback onChanged,
    required int? Function() total,
    Future<int?> Function()? read,
  }) {
    _checkoutTotal = total;
    _checkoutChanged = onChanged;
    checkoutBalance = CheckoutBalance(
      placement: placement,
      onChanged: onChanged,
      read: read,
    );
    unawaited(checkoutBalance.load());
  }

  int? get balancePiasters => checkoutBalance.piasters;

  bool get useBalance => checkoutBalance.use;

  bool get balanceCoversTotal => checkoutBalance.covers(_checkoutTotal?.call());

  void setUseBalance(bool value) {
    if (checkoutBalance.choose(value, total: _checkoutTotal?.call())) {
      _checkoutChanged?.call();
    }
  }
}
