/// The quote's refusal codes, said in the customer's language. One place for
/// the mapping, the same shape checkout_failure_text.dart uses for place_order,
/// so a new quote code is added once and an unknown code falls back to a line
/// that does not blame the customer's connection.
library;

import '../../l10n/cart_localizations.dart';

/// True when trying the same read again cannot change the answer: there is no
/// address to price for, the address this order named is gone, or the session
/// ended. The card offers no retry for these, because a retry re-sends the same
/// request and draws the same sentence; the line itself names the way out.
bool quoteFailureNeedsNoRetry(String? code) =>
    code == 'quote_cart:no_address' ||
    code == 'quote_cart:address_gone' ||
    code == 'quote_cart:not_signed_in';

/// The line the summary card shows when the server would not price the cart.
///
/// [code] is the server's own (`quote_cart:<code>`, 0359), `quote_cart:address_gone`
/// for an address deleted on another phone, or null when the read never reached
/// the server at all.
///
/// Every arm names what happened and what the customer can do about it. The
/// last two are the honest fallbacks: a read that never arrived is a connection
/// problem and says so; a refusal with a code this build does not know is the
/// server answering, so it does not pretend the phone is offline.
String quoteFailureText(CartLocalizations l10n, {required String? code}) =>
    switch (code) {
      // nothing came back from the server: offline, or the request never left
      null => l10n.pricingFailed,
      // 0359: the customer has no address to deliver to
      'quote_cart:no_address' => l10n.addressNeedOne,
      // 0359 raises no_address for this one too, but the read asked for an
      // address, so the address it asked about is the one that went away
      'quote_cart:address_gone' => l10n.quoteErrorAddressGone,
      // 0359: the shop has no active branch to send from
      'quote_cart:vendor_unavailable' => l10n.orderErrorVendorUnavailable,
      // 0359 raises one code for an item gone from the menu, an item sold out
      // and a shop that is switched off, and it names no line, so a refusal
      // cannot drop the line it refused. The line says what is true: the item
      // cannot be ordered, and the customer checks the lines. It does not claim
      // the cart was updated, which is the place-order sentence's job.
      'quote_cart:item_unavailable' => l10n.quoteErrorItemUnavailable,
      'quote_cart:option_unavailable' => l10n.orderErrorOptionUnavailable,
      'quote_cart:options_invalid' => l10n.orderErrorOptionsInvalid,
      'quote_cart:one_home_kitchen' => l10n.orderErrorOneHomeKitchen,
      'quote_cart:pickup_home_kitchen' => l10n.orderErrorPickupHomeKitchen,
      // 0359 raises this for a missing point on the address OR on the shop's
      // branch, and the server does not say which, so the line names both
      // instead of sending a customer who has a point back to the map
      'quote_cart:no_location' => l10n.quoteErrorNoPoint,
      'quote_cart:not_signed_in' => l10n.quoteErrorSignedOut,
      'quote_cart:invalid_fulfilment' => l10n.orderErrorInvalidFulfilment,
      'quote_cart:invalid_lines' => l10n.quoteErrorInvalidLines,
      // 0369: a weighed line the server cannot price, and which of the three
      // things is wrong. Each is its own sentence: "pick an amount" is no help
      // to a customer whose shop has not set a kilo price.
      'quote_cart:weight_amount_required' => l10n.orderErrorWeightAmountRequired,
      'quote_cart:weight_amount_invalid' => l10n.orderErrorWeightAmountInvalid,
      'quote_cart:weight_price_missing' => l10n.orderErrorWeightPriceMissing,
      _ => l10n.quoteRefusedUnknown,
    };
