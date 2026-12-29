/// The price and the promo code as the cart's screens read them.
///
/// Its own file because the view model is at the file-size cap (AGENTS.md rule
/// 4) and this is one story: what the server said the order costs, why it said
/// no, and what it says a code is worth. The view model owns the two objects
/// behind it and mixes this in, so a screen keeps reading `viewModel.quote` and
/// `viewModel.promoInvalid` and nothing moves at the call sites.
library;

import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'cart_pricing.dart';
import 'cart_promo_flow.dart';

mixin CartPriceSurface on ChangeNotifier {
  /// The cart's price and the two moments it is taken again.
  CartPricing get pricing;

  /// The code side of the checkout: what the backend priced, and the code that
  /// arrived before the cart had a price to price it against.
  CartPromoFlow get promoFlow;

  /// The server's answer for this cart, or null before one lands.
  CartQuote? get quote => pricing.quote;

  bool get quoteReading => pricing.reading;

  bool get quoteFailed => pricing.failed;

  /// Why the quote was refused, in the server's own code, or null when nothing
  /// came back. The summary card turns it into the sentence for that reason.
  String? get quoteFailureCode => pricing.failureCode;

  void retryQuote() => pricing.retry();

  PromoPrice? get appliedPromo => promoFlow.applied;

  bool get promoApplying => promoFlow.applying;

  bool get promoInvalid => promoFlow.invalid;

  /// Why the last code was refused, in the backend's own word, so the field can
  /// say the reason instead of one sentence for six of them.
  String? get promoRefusal => promoFlow.refusal;

  /// Apply: empty input is ignored, a new code replaces the applied one.
  Future<void> applyPromo(String code) => promoFlow.apply(code);

  void promoTextChanged() => promoFlow.textChanged();

  void removePromo() => promoFlow.remove();
}
