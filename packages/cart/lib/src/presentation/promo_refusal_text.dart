/// The promo code's refusal reasons, said in the customer's language. One place
/// for the mapping, the same shape the quote and the checkout use, so a new
/// reason is added once.
///
/// The sentences are the cart's own, not the place-order ones: a code the
/// customer is still typing has not failed an order, and the long lines that
/// say "the order wasn't placed" are for the tap that was refused.
library;

import '../../l10n/cart_localizations.dart';

/// The line under the promo field when the backend refused the code.
///
/// [reason] is the backend's own (`price_cart_promo`, 0029 and 0044), or null
/// when the refusal carried none.
String promoRefusalText(CartLocalizations l10n, {required String? reason}) =>
    switch (reason) {
      'not_found' => l10n.promoCodeNotFound,
      'not_in_period' => l10n.promoCodeNotInPeriod,
      'already_used' => l10n.promoCodeAlreadyUsed,
      'exhausted' => l10n.promoCodeExhausted,
      'not_signed_in' => l10n.promoCodeSignedOut,
      // the price call threw: the code was never checked, so the line says that
      // rather than pretending the code is wrong
      'failed' => l10n.promoCheckFailed,
      // 'invalid' and anything this build does not know: the honest line that
      // does not claim to know why
      _ => l10n.invalidPromo,
    };
