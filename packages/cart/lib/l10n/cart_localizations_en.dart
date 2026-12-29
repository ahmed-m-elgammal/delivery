// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'cart_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CartLocalizationsEn extends CartLocalizations {
  CartLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get checkoutTitle => 'Checkout';

  @override
  String get stepCart => 'Cart';

  @override
  String get stepAddress => 'Address';

  @override
  String get stepPayment => 'Payment';

  @override
  String get stepContinue => 'Continue';

  @override
  String get deliverTo => 'Deliver to';

  @override
  String get changeAddress => 'Change';

  @override
  String get addMoreItems => 'Add more items';

  @override
  String get itemsLabel => 'Items';

  @override
  String get deliveryLabel => 'Delivery';

  @override
  String get discountLabel => 'Discount';

  @override
  String get totalLabel => 'Total';

  @override
  String get promoCodeHint => 'Promo code';

  @override
  String get applyPromo => 'Apply';

  @override
  String get invalidPromo => 'This code doesn\'t work. Check it and try again.';

  @override
  String get removePromo => 'Remove';

  @override
  String get cashOnDelivery => 'Cash on delivery';

  @override
  String get payTheRider => 'Pay the rider when it arrives';

  @override
  String placeOrder(String total) {
    return 'Confirm order · $total';
  }

  @override
  String get orderPlacedTitle => 'Order placed!';

  @override
  String orderPlacedMessage(String orderNumber) {
    return 'The vendor will confirm your order shortly. Order number: $orderNumber. We are confirming your total.';
  }

  @override
  String orderPlacedMessageWithTotal(String orderNumber, String total) {
    return 'The vendor will confirm your order shortly. Order number: $orderNumber. You pay $total in cash.';
  }

  @override
  String get orderPlacedTotalChanged =>
      'The total changed while you were ordering, so it may not match what you saw before.';

  @override
  String get orderPlacedTrack => 'Track your order';

  @override
  String get orderPlaceFailed =>
      'Couldn\'t place your order. Please try again.';

  @override
  String get orderErrorVendorBusy =>
      'The vendor is busy right now, so the order wasn\'t sent. Try again in a little while.';

  @override
  String get orderErrorVendorClosed =>
      'The vendor is closed right now, so the order wasn\'t sent. Try again when they open.';

  @override
  String get orderErrorVendorUnavailable =>
      'The vendor can\'t take orders right now, so nothing was sent.';

  @override
  String get orderErrorItemUnavailable =>
      'One of the items you picked isn\'t available right now. We updated your cart: check the items and place the order again.';

  @override
  String get orderErrorItemNotFound =>
      'One of the items you picked is no longer on the menu. We updated your cart: check the items and place the order again.';

  @override
  String get orderErrorWeightItem =>
      'Items sold by weight can\'t be ordered in the app yet. Remove that line and try again.';

  @override
  String get orderErrorOutstandingDebt =>
      'There\'s an unpaid balance on your account, so the order wasn\'t sent. Settle it with support and try again.';

  @override
  String get orderErrorBlocked =>
      'This account can\'t place orders right now. Contact support and we\'ll sort it out.';

  @override
  String get orderErrorTooManyVendors =>
      'Your cart has more vendors than one order can take. Order from one vendor at a time.';

  @override
  String orderErrorTotalMoved(String total) {
    return 'The total is now $total, so nothing was ordered. Check it and tap again.';
  }

  @override
  String get orderErrorSlotFull => 'That time is taken. Choose another one.';

  @override
  String get orderErrorDayFull => 'Fully booked for that day. Try another day.';

  @override
  String get scheduleTitle => 'When?';

  @override
  String get scheduleNow => 'As soon as possible';

  @override
  String get scheduleChecking => 'Checking the times this shop can take...';

  @override
  String get scheduleUnavailable =>
      'This shop is not taking scheduled orders right now. You can order for now, or try again in a little while.';

  @override
  String get scheduleTimeGone =>
      'That time is no longer available, so we picked the nearest one. You can change it below.';

  @override
  String get scheduleTapGone =>
      'That time has gone. These are the times this shop can take now.';

  @override
  String get scheduleRestoredGone =>
      'The time you picked for this order has gone, so it is for as soon as possible now. You can pick a time again.';

  @override
  String get scheduleEarlier => 'Earlier';

  @override
  String get scheduleLater => 'Later';

  @override
  String scheduleBy(String time) {
    return 'by $time';
  }

  @override
  String scheduleInMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'in $minutes minutes',
      one: 'in 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get scheduleInHalfHour => 'in half an hour';

  @override
  String scheduleInHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'in $hours hours',
      one: 'in 1 hour',
    );
    return '$_temp0';
  }

  @override
  String scheduleInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'in 1 day',
    );
    return '$_temp0';
  }

  @override
  String deliverToScheduledAt(String time) {
    return 'Scheduled for $time today';
  }

  @override
  String get orderErrorOneHomeKitchen =>
      'A home kitchen\'s order is her food alone. Take the other shop out of the cart, or order from it on its own.';

  @override
  String get orderErrorPickupHomeKitchen =>
      'Home food is delivered, not collected. Switch to delivery, or order from a shop that offers pickup.';

  @override
  String get orderErrorSlotTooSoon =>
      'That time is too soon now. Pick a later one - the shop needs a little notice.';

  @override
  String get orderErrorSlotTooFar =>
      'That time is past tonight. A scheduled order is for today only, so pick an earlier one.';

  @override
  String get orderErrorMixedDeliveryModes =>
      'Your cart mixes vendors that deliver differently. Order from one vendor at a time.';

  @override
  String get orderErrorNotSignedIn => 'Sign in again to place the order.';

  @override
  String get promoErrorAlreadyUsed =>
      'This code was already used, so the order wasn\'t placed. Your cart is still here, without the discount.';

  @override
  String get promoErrorNotFound =>
      'That code doesn\'t exist any more, so the order wasn\'t placed. Your cart is still here, without the discount.';

  @override
  String get promoErrorExhausted =>
      'That code has been used up, so the order wasn\'t placed. Your cart is still here, without the discount.';

  @override
  String get promoErrorNotInPeriod =>
      'That code isn\'t valid right now, so the order wasn\'t placed. Your cart is still here, without the discount.';

  @override
  String get promoErrorAlreadyApplied =>
      'That code is already on this order, so it wasn\'t placed again. Your cart is still here, without the discount.';

  @override
  String get promoErrorInvalid =>
      'We couldn\'t use that code, so the order wasn\'t placed. Your cart is still here, without the discount.';

  @override
  String get cartCheckingAvailability => 'Checking prices and availability...';

  @override
  String get cartLinesUpdated =>
      'Your cart changed: some prices or items are not what they were. Check the lines before you place the order.';

  @override
  String get cashOnlyNote => 'Cash only. No card, no online payment.';

  @override
  String get supportCall => 'Call us';

  @override
  String get supportWhatsApp => 'WhatsApp us';

  @override
  String get emptyCartTitle => 'Your cart is empty';

  @override
  String get emptyCartMessage =>
      'Browse vendors near you and add items to your cart.';

  @override
  String get browseVendors => 'Browse vendors';

  @override
  String get currencyEgp => 'EGP';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get specialRequestLabel => 'Special request (optional)';

  @override
  String get specialRequestHint =>
      'No spicy, extra bread, call me when you arrive';

  @override
  String get addressTitle => 'Delivery address';

  @override
  String get addressLineLabel => 'Address';

  @override
  String get addressPhoneLabel => 'Mobile number';

  @override
  String get addressLabelOptional => 'Name this address (optional)';

  @override
  String get addressDetailsTitle => 'Door details (optional)';

  @override
  String get addressFloorLabel => 'Floor';

  @override
  String get addressApartmentLabel => 'Flat';

  @override
  String get addressLandmarkLabel => 'Landmark (what\'s it next to?)';

  @override
  String get addressNoteLabel => 'Note for the rider (optional)';

  @override
  String get useMyLocation => 'Use my current location';

  @override
  String get chooseOnMap => 'Choose on map';

  @override
  String get pinPickerTitle => 'Choose your address';

  @override
  String get pinConfirm => 'Use this point';

  @override
  String get pinMapEmptyTitle => 'The map isn\'t available.';

  @override
  String get pinMapNoPointTitle => 'The map has no point to open on yet.';

  @override
  String get pinTypeAddress => 'Type the address instead';

  @override
  String get locationFound => 'Location found';

  @override
  String get locationUnavailable =>
      'Couldn\'t get your location. Check that location is on and allow the app to use it.';

  @override
  String get addressSave => 'Save address';

  @override
  String get addressSaving => 'Saving...';

  @override
  String get addressSaveFailed => 'The address didn\'t save. Try again.';

  @override
  String get addressErrorInvalidLine => 'Write the address.';

  @override
  String get addressErrorInvalidPhone =>
      'Write a phone number a rider can call.';

  @override
  String get addressErrorInvalidLocation =>
      'That location isn\'t usable. Try again.';

  @override
  String get addressErrorLabelTooLong => 'That name is too long.';

  @override
  String get addressErrorDetailsTooLong =>
      'The floor, flat, landmark or note is too long. Shorten it.';

  @override
  String get addressErrorTooMany =>
      'You\'ve saved all the addresses you can. Delete one to add another.';

  @override
  String get addressNeedOne => 'Add a delivery address to place the order.';

  @override
  String get addressAdded => 'Address saved';

  @override
  String get addressAddTitle => 'Add a delivery address';

  @override
  String get addressDefaultLabel => 'My address';

  @override
  String get profileTitle => 'Complete your details';

  @override
  String get profileNameLabel => 'Your name';

  @override
  String get profileSave => 'Save and continue';

  @override
  String get profileSaveFailed => 'That did not save. Try again.';

  @override
  String get profileErrorInvalidName => 'Your name is too long. Shorten it.';

  @override
  String get profileErrorSignInAgain => 'Sign in again to save your details.';

  @override
  String get profileErrorStatusFailed =>
      'We couldn\'t read your details. Try again.';

  @override
  String get profileHalfSaved =>
      'Your name and phone are saved. Only the address is left.';

  @override
  String get addressLocationHint =>
      'The rider drives to the map point. Type the address, then tap Use my current location.';

  @override
  String get addressNoPointNote =>
      'No map point on this address. The rider can\'t route to your door and will call you when they arrive.';

  @override
  String get addressCityOnlyHint =>
      'Only the city was found at this spot. Type the street name.';

  @override
  String get profileNeedsName => 'Enter your name to continue.';

  @override
  String get profileNeedsPhone => 'Enter your mobile number to continue.';

  @override
  String get profileNeedsAddress => 'Enter the address to continue.';

  @override
  String promoDiscountLine(String amount) {
    return '$amount EGP off your order';
  }

  @override
  String get fulfilmentDelivery => 'Delivery';

  @override
  String get fulfilmentPickup => 'Pickup';

  @override
  String get pickupPointLabel => 'Pick up from';

  @override
  String get pickupBlockedOneVendor =>
      'Pickup is one branch at a time. Your cart has more than one vendor.';

  @override
  String get pickupBlockedNoBranch =>
      'This vendor has no branch to collect from yet.';

  @override
  String get cashAtBranch => 'Cash at the branch';

  @override
  String get payAtBranch => 'Pay when you collect your order';

  @override
  String reorderSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items were left out.',
      one: '1 item was left out.',
    );
    return 'Some items are no longer available. $_temp0';
  }

  @override
  String get reorderNothing => 'None of those items are available right now.';

  @override
  String reorderSkippedVendors(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    String _temp1 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max shops',
      one: '1 shop',
    );
    return '$_temp0 stayed out: a cart holds up to $_temp1.';
  }

  @override
  String get addressPickerTitle => 'Choose the delivery address';

  @override
  String get addressPickerEmpty =>
      'No saved address yet. Add one to place the order.';

  @override
  String get addressesLoadFailed => 'We couldn\'t load your saved addresses.';

  @override
  String get addressesRetry => 'Try again';

  @override
  String get addNewAddress => 'Add a new address';

  @override
  String get addressIsDefault => 'Default';

  @override
  String get orderErrorAddressNotFound =>
      'The address you picked is no longer saved. Choose another one.';

  @override
  String get orderErrorAddressNoPoint =>
      'This address has no map point, and this delivery is priced by distance. Pick a point on the map and try again.';

  @override
  String get orderErrorOptionsInvalid =>
      'This item\'s choices changed. Check the item and try again.';

  @override
  String get orderErrorOptionUnavailable =>
      'One of the choices on this item is sold out.';

  @override
  String orderSummaryWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Order Summary ($count items)',
      one: 'Order Summary (1 item)',
    );
    return '$_temp0';
  }

  @override
  String get orderSummaryDetails => 'What\'s in your order';

  @override
  String get orderSummaryShowItems => 'Show the items';

  @override
  String get pricingWaiting => 'Pricing your order...';

  @override
  String get pricingFailed =>
      'We couldn\'t price your order. Check your connection and try again.';

  @override
  String get pricingRetry => 'Try again';

  @override
  String get promoCodeTitle => 'Promo code';

  @override
  String get promoCodeSubtitle => 'Have a code? Enter it here';

  @override
  String get promoCodeCancel => 'Cancel';

  @override
  String get specialRequestTitle => 'Special request';

  @override
  String get specialRequestSubtitle => 'Add a note for the shop or the rider';

  @override
  String get specialRequestSave => 'Save note';

  @override
  String get paymentMethodTitle => 'Payment method';

  @override
  String get freeCancelUntilAccepted => 'Cancel free until the shop accepts';

  @override
  String get placeOrderPlain => 'Confirm order';

  @override
  String get orderErrorProfileIncomplete =>
      'Your profile isn\'t complete yet, so the order wasn\'t sent. Add your name and mobile number and try again.';

  @override
  String get orderErrorInvalidFulfilment =>
      'We couldn\'t tell whether this order is delivered or collected. Choose one and try again.';

  @override
  String get orderErrorInvalidLines =>
      'Something in your cart couldn\'t be read. Check the items and place the order again.';

  @override
  String get orderErrorNoteTooLong =>
      'Your special request is too long. Shorten it and try again.';

  @override
  String get orderErrorInvalidIdempotencyKey =>
      'That checkout couldn\'t be sent. Place the order again.';

  @override
  String get orderErrorPickupOneVendor =>
      'Pickup is one shop at a time. Your cart has more than one vendor.';

  @override
  String cartLineAddAnother(String item) {
    return 'Add another $item';
  }

  @override
  String cartLineRemoveOne(String item) {
    return 'Remove one $item';
  }

  @override
  String get clearCart => 'Clear all';

  @override
  String get emptyCartConfirmTitle => 'Empty the cart?';

  @override
  String get emptyCartConfirmAction => 'Empty';

  @override
  String get cancelAction => 'Cancel';

  @override
  String emptyCartConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items will be removed.',
      one: '1 item will be removed.',
    );
    return '$_temp0';
  }

  @override
  String get cartNotSavedOnDevice =>
      'This phone could not save the cart. It may come back next time.';

  @override
  String get cartNotSavedRetry => 'Try again';

  @override
  String get pinOutsideMap => 'This point is outside the map.';

  @override
  String get quoteErrorSignedOut => 'Sign in again to price your order.';

  @override
  String get quoteRefusedUnknown =>
      'We couldn\'t price your order just now. Try again in a moment.';

  @override
  String get addressErrorProfileIncomplete =>
      'Your details aren\'t saved yet, so this address can\'t be saved. Add your name and number first.';

  @override
  String get promoCodeNotFound =>
      'That code doesn\'t exist. Check it and try again.';

  @override
  String get promoCodeNotInPeriod => 'That code isn\'t valid right now.';

  @override
  String get promoCodeAlreadyUsed => 'You\'ve already used this code.';

  @override
  String get promoCodeExhausted => 'That code has been used up.';

  @override
  String get promoCodeSignedOut => 'Sign in again to use a code.';

  @override
  String get quoteErrorItemUnavailable =>
      'One of the items in your cart can\'t be ordered right now. Check the items and try again.';

  @override
  String get quoteErrorInvalidLines =>
      'Something in your cart couldn\'t be read. Check the items and try again.';

  @override
  String get quoteErrorNoPoint =>
      'We can\'t work out the distance for this order: the address or the shop has no map point. Try another address, or try again later.';

  @override
  String get addressErrorBlocked =>
      'This address can\'t be saved right now. Contact support and we\'ll sort it out.';

  @override
  String get promoCheckFailed =>
      'We couldn\'t check that code just now. Try again in a moment.';

  @override
  String get promoNeedsPrice =>
      'A code is checked once your order has a price.';

  @override
  String get profileErrorNoAccount =>
      'Your account details are missing. Sign out and sign in again.';

  @override
  String get quoteErrorAddressGone =>
      'The address this order was going to is no longer saved. Choose another address, or add one.';

  @override
  String checkoutPrepPastClose(int prep, int left) {
    String _temp0 = intl.Intl.pluralLogic(
      prep,
      locale: localeName,
      other: '$prep minutes',
      one: '1 minute',
    );
    String _temp1 = intl.Intl.pluralLogic(
      left,
      locale: localeName,
      other: '$left minutes',
      one: '1 minute',
    );
    return 'This shop needs $_temp0 and closes in $_temp1';
  }

  @override
  String get orderErrorWeightAmountRequired =>
      'Choose how much of this item you want, then try again.';

  @override
  String get orderErrorWeightAmountInvalid =>
      'The amount on that line is not one this shop sells. Pick another amount.';

  @override
  String get orderErrorWeightPriceMissing =>
      'This shop has not set a price per kilo for this item, so it cannot be sold yet.';

  @override
  String cartLineWeightGrams(String value) {
    return '$value g';
  }

  @override
  String cartLineWeightKilograms(String value) {
    return '$value kg';
  }

  @override
  String get cartWeightAmountGone => 'The amount you chose is no longer sold.';
}
