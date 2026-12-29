/// The checkout's refusal codes, said in the customer's language. One place for
/// the mapping (the same shape the address screen uses for add_address), so a
/// new backend code is added once and an unknown code falls back to the generic
/// line, never to server prose.
library;

import 'package:core/core.dart';

import '../../l10n/cart_localizations.dart';

/// The line checkout shows when placement was refused.
///
/// [code] is the backend's own (`place_order:<code>`, or `quote_cart:<code>`),
/// or null when the failure never reached the server. [needsAddress] keeps the
/// missing-address case on its own line, because the screen offers the address
/// screen next to it.
String checkoutFailureText(
  CartLocalizations l10n, {
  required String? code,
  required bool needsAddress,
  int? serverTotalPiasters,
  String lang = 'en',
}) {
  if (needsAddress) return l10n.addressNeedOne;
  return switch (code) {
    // 0366: the order was priced differently from the total the customer was
    // shown, so nothing was placed. The button carries the new total; this line
    // says why it is a second tap rather than the order they expected.
    'place_order:total_moved' => l10n.orderErrorTotalMoved(
      serverTotalPiasters == null
          ? ''
          : l10n.moneyAmount(
              AppNumberFormat.egpFromPiasters(serverTotalPiasters, lang),
              l10n.currencyEgp,
            ),
    ),
    'place_order:vendor_busy' => l10n.orderErrorVendorBusy,
    'place_order:vendor_closed' => l10n.orderErrorVendorClosed,
    'place_order:vendor_unavailable' => l10n.orderErrorVendorUnavailable,
    'place_order:item_unavailable' => l10n.orderErrorItemUnavailable,
    'place_order:item_not_found' => l10n.orderErrorItemNotFound,
    'place_order:address_not_found' => l10n.orderErrorAddressNotFound,
    // The address saved without a point (0175) and this delivery is priced by
    // distance, so there is nothing honest to charge. The customer's way out is
    // the map, which is why the line says so instead of failing generically.
    'place_order:address_no_location' => l10n.orderErrorAddressNoPoint,
    // The quote says the same thing a step earlier (0167:126). The cart reader
    // stays silent on a quote refusal and falls back to the card's fee, so this
    // arm is here for the day a caller hands the code over, not because the
    // screen sees it today. It uses the quote's own line, not the address one:
    // 0359 raises this code for a missing point on the address OR on the shop's
    // branch and does not say which, so the line must name both (the two lines
    // drifted apart once already).
    'quote_cart:no_location' => l10n.quoteErrorNoPoint,
    // 0371: the old blanket refusal is gone; a weighed line is placed, and the
    // three reasons it cannot be priced are said in the customer's words
    'place_order:weight_item_not_supported' => l10n.orderErrorWeightItem,
    'place_order:weight_amount_required' => l10n.orderErrorWeightAmountRequired,
    'place_order:weight_amount_invalid' => l10n.orderErrorWeightAmountInvalid,
    'place_order:weight_price_missing' => l10n.orderErrorWeightPriceMissing,
    'place_order:options_invalid' => l10n.orderErrorOptionsInvalid,
    'place_order:option_unavailable' => l10n.orderErrorOptionUnavailable,
    'place_order:outstanding_debt' => l10n.orderErrorOutstandingDebt,
    'place_order:blocked' => l10n.orderErrorBlocked,
    'place_order:too_many_vendors' => l10n.orderErrorTooManyVendors,
    // 0344: a home kitchen's bag shares with no other shop, said here as the
    // quote says it and as placement refuses it
    'place_order:one_home_kitchen' => l10n.orderErrorOneHomeKitchen,
    // 0346: her slot or her day is full
    'place_order:slot_full' => l10n.orderErrorSlotFull,
    'place_order:day_full' => l10n.orderErrorDayFull,
    'quote_cart:one_home_kitchen' => l10n.orderErrorOneHomeKitchen,
    // 0359: her food is delivered, never collected - refused by the quote
    // before checkout and by place_order at the last tap
    'quote_cart:pickup_home_kitchen' => l10n.orderErrorPickupHomeKitchen,
    'place_order:pickup_home_kitchen' => l10n.orderErrorPickupHomeKitchen,
    // 0351: the chosen time is inside the floor or past midnight
    'place_order:slot_too_soon' => l10n.orderErrorSlotTooSoon,
    'place_order:slot_too_far' => l10n.orderErrorSlotTooFar,
    'place_order:mixed_delivery_modes' => l10n.orderErrorMixedDeliveryModes,
    'place_order:not_signed_in' => l10n.orderErrorNotSignedIn,
    'place_order:profile_incomplete' => l10n.orderErrorProfileIncomplete,
    'place_order:invalid_fulfilment' => l10n.orderErrorInvalidFulfilment,
    'place_order:invalid_lines' => l10n.orderErrorInvalidLines,
    'place_order:note_too_long' => l10n.orderErrorNoteTooLong,
    'place_order:invalid_idempotency_key' => l10n.orderErrorInvalidIdempotencyKey,
    'place_order:pickup_one_vendor' => l10n.orderErrorPickupOneVendor,
    'place_order:promo_already_used' => l10n.promoErrorAlreadyUsed,
    'place_order:promo_not_found' => l10n.promoErrorNotFound,
    'place_order:promo_exhausted' => l10n.promoErrorExhausted,
    'place_order:promo_not_in_period' => l10n.promoErrorNotInPeriod,
    'place_order:promo_already_applied' => l10n.promoErrorAlreadyApplied,
    final other when other != null && other.startsWith('place_order:promo_') =>
      l10n.promoErrorInvalid,
    _ => l10n.orderPlaceFailed,
  };
}

/// True when the refusal means the menu moved under the cart: the customer has
/// to see the lines again, so checkout re-reads the live menu instead of
/// leaving a cart that will be refused again.
bool checkoutFailureMovesMenu(String? code) =>
    code == 'place_order:item_unavailable' ||
    code == 'place_order:item_not_found' ||
    code == 'place_order:weight_item_not_supported' ||
    // the choices the cart holds are no longer the ones the item sells
    code == 'place_order:options_invalid' ||
    code == 'place_order:option_unavailable';

/// True when the promo code is what the server refused. place_order rolls the
/// whole order back (0045), so the discount the cart still shows is not real
/// and has to go before the customer reads the total again.
bool checkoutFailureClearsPromo(String? code) =>
    code != null && code.startsWith('place_order:promo_');
