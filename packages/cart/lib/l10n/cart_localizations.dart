import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'cart_localizations_ar.dart';
import 'cart_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CartLocalizations
/// returned by `CartLocalizations.of(context)`.
///
/// Applications need to include `CartLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/cart_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CartLocalizations.localizationsDelegates,
///   supportedLocales: CartLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the CartLocalizations.supportedLocales
/// property.
abstract class CartLocalizations {
  CartLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CartLocalizations of(BuildContext context) {
    return Localizations.of<CartLocalizations>(context, CartLocalizations)!;
  }

  static const LocalizationsDelegate<CartLocalizations> delegate =
      _CartLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// Cart screen title (tasks 5.24: checkout is the cart itself).
  ///
  /// In en, this message translates to:
  /// **'Checkout'**
  String get checkoutTitle;

  /// Checkout step strip: what the customer is buying
  ///
  /// In en, this message translates to:
  /// **'Cart'**
  String get stepCart;

  /// Checkout step strip: where the order goes and when
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get stepAddress;

  /// Checkout step strip: what the customer pays, and the confirm
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get stepPayment;

  /// Checkout bottom bar: forward to the next step
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get stepContinue;

  /// Label above the delivery address card (wireframe 3-checkout).
  ///
  /// In en, this message translates to:
  /// **'Deliver to'**
  String get deliverTo;

  /// Link to change the delivery address.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeAddress;

  /// Link that returns to the vendor page to add more items.
  ///
  /// In en, this message translates to:
  /// **'Add more items'**
  String get addMoreItems;

  /// Fee breakdown row: items subtotal.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get itemsLabel;

  /// Fee breakdown row: delivery fee.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get deliveryLabel;

  /// Fee breakdown row for the applied promo discount (plain breakdown, tasks 5.9).
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discountLabel;

  /// Fee breakdown row: grand total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalLabel;

  /// Promo code field label (tasks 5.9/5.10 promo apply flow).
  ///
  /// In en, this message translates to:
  /// **'Promo code'**
  String get promoCodeHint;

  /// Promo apply button (tasks 5.9/5.10).
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyPromo;

  /// Promo field error after a code fails validation (app voice: plain, friendly).
  ///
  /// In en, this message translates to:
  /// **'This code doesn\'t work. Check it and try again.'**
  String get invalidPromo;

  /// Tooltip of the button that removes the applied promo.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removePromo;

  /// Payment method row title.
  ///
  /// In en, this message translates to:
  /// **'Cash on delivery'**
  String get cashOnDelivery;

  /// Payment method row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Pay the rider when it arrives'**
  String get payTheRider;

  /// Place order button with the grand total (tasks 5.9).
  ///
  /// In en, this message translates to:
  /// **'Confirm order · {total}'**
  String placeOrder(String total);

  /// Success state title after the order is placed (tasks 5.9; tracking screen is tasks 5.12).
  ///
  /// In en, this message translates to:
  /// **'Order placed!'**
  String get orderPlacedTitle;

  /// Success state message when the order was created but its total could not be read back, so the screen says the total is being confirmed rather than printing the number the client sent; the order number arrives pre-formatted via AppNumberFormat.digitsOf (Western digits in both languages).
  ///
  /// In en, this message translates to:
  /// **'The shop will confirm your order in a moment. Your order number is {orderNumber}. Your total is still being worked out.'**
  String orderPlacedMessage(String orderNumber);

  /// Success state message with the total the server created the order for (read back from the order row, formatted with moneyAmount), so a cash customer reads the number they will hand over.
  ///
  /// In en, this message translates to:
  /// **'The shop will confirm your order in a moment. Your order number is {orderNumber}. You pay {total} in cash.'**
  String orderPlacedMessageWithTotal(String orderNumber, String total);

  /// Success state, second line, only when the total the server set differs from the quote checkout showed. Never replaces the amount: the customer pays the server's number.
  ///
  /// In en, this message translates to:
  /// **'That\'s a little different from the total you saw. This is the one you pay.'**
  String get orderPlacedTotalChanged;

  /// Success state action that opens order tracking (tasks 5.12).
  ///
  /// In en, this message translates to:
  /// **'Track your order'**
  String get orderPlacedTrack;

  /// Inline error above the Place order button when placement fails; the button stays usable (same copy pattern as loadError).
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm your order. Try again.'**
  String get orderPlaceFailed;

  /// Checkout refusal place_order:vendor_busy: the vendor is too busy to take the order.
  ///
  /// In en, this message translates to:
  /// **'The shop is busy right now, so your order didn\'t go through. Try again in a few minutes.'**
  String get orderErrorVendorBusy;

  /// Checkout refusal place_order:vendor_closed: the vendor's hours say closed.
  ///
  /// In en, this message translates to:
  /// **'The shop is closed right now, so your order didn\'t go through. Try again when it opens.'**
  String get orderErrorVendorClosed;

  /// Checkout refusal place_order:vendor_unavailable: the vendor is not accepting orders.
  ///
  /// In en, this message translates to:
  /// **'The shop can\'t take orders right now. Your cart is still here.'**
  String get orderErrorVendorUnavailable;

  /// Checkout refusal place_order:item_unavailable: an item is sold out or paused; the app refreshes the menu and drops the line.
  ///
  /// In en, this message translates to:
  /// **'One of your items isn\'t available right now. We took it out of your cart, so check the items and place the order again.'**
  String get orderErrorItemUnavailable;

  /// Checkout refusal place_order:item_not_found: the variant is gone from the menu.
  ///
  /// In en, this message translates to:
  /// **'One of your items isn\'t on the menu any more. We took it out of your cart, so check the items and place the order again.'**
  String get orderErrorItemNotFound;

  /// Checkout refusal place_order:weight_item_not_supported: sold-by-weight items are not orderable in v1.
  ///
  /// In en, this message translates to:
  /// **'This item is sold by weight, so it can\'t be part of this order. Take it out to place the order.'**
  String get orderErrorWeightItem;

  /// Checkout refusal place_order:outstanding_debt: the customer owes money from an earlier order.
  ///
  /// In en, this message translates to:
  /// **'There\'s an unpaid amount on your account, so this order can\'t go through yet. Tell us and we\'ll sort it out.'**
  String get orderErrorOutstandingDebt;

  /// Checkout refusal place_order:blocked: the customer account is blocked. The line names no screen: the app has no Help screen (31 Dec 2026).
  ///
  /// In en, this message translates to:
  /// **'This account can\'t place orders right now. Tell us and we\'ll sort it out.'**
  String get orderErrorBlocked;

  /// Checkout refusal place_order:too_many_vendors: max_vendors_per_cart is exceeded.
  ///
  /// In en, this message translates to:
  /// **'A cart holds a few shops at a time. Take shops out until the rest fit, then order them one shop at a time.'**
  String get orderErrorTooManyVendors;

  /// Checkout refusal place_order:total_moved (0366): the order was priced differently from the total the customer saw, so nothing was placed. Carries the server's own total.
  ///
  /// In en, this message translates to:
  /// **'The total is now {total}, so nothing was ordered. Check it and tap again.'**
  String orderErrorTotalMoved(String total);

  /// The vendor's capacity for that slot is full (0346).
  ///
  /// In en, this message translates to:
  /// **'That time is taken. Choose another one.'**
  String get orderErrorSlotFull;

  /// The vendor's capacity for that day is full (0346).
  ///
  /// In en, this message translates to:
  /// **'Fully booked for that day. Try another day.'**
  String get orderErrorDayFull;

  /// Label of the scheduled-order time row in the cart (0345).
  ///
  /// In en, this message translates to:
  /// **'When?'**
  String get scheduleTitle;

  /// The default, unscheduled choice in the time row (0345).
  ///
  /// In en, this message translates to:
  /// **'As soon as possible'**
  String get scheduleNow;

  /// Shown in the time sheet while schedule_slots answers (0354).
  ///
  /// In en, this message translates to:
  /// **'Checking the times this shop can take...'**
  String get scheduleChecking;

  /// Shown when schedule_slots has no times to offer, or could not be reached (0354). The app never invents a time.
  ///
  /// In en, this message translates to:
  /// **'This shop is not taking scheduled orders right now. You can order for now, or try again in a little while.'**
  String get scheduleUnavailable;

  /// Shown when the chosen slot dropped out of the server's list and the picker moved to the nearest legal one (0354).
  ///
  /// In en, this message translates to:
  /// **'That time is no longer available, so we picked the nearest one. You can change it below.'**
  String get scheduleTimeGone;

  /// Shown in the time sheet when the customer taps a time that has already gone while the sheet was open (0354). The list is read again rather than the tap doing nothing at all.
  ///
  /// In en, this message translates to:
  /// **'That time has gone. These are the times this shop can take now.'**
  String get scheduleTapGone;

  /// Shown under the time row when the cart comes back from the device with a time that has already gone, so the order reads as soon as possible again (0352). Silently reverting is the failure this prevents: the customer would not know until the food was cooked for a time they were not there for.
  ///
  /// In en, this message translates to:
  /// **'The time you picked for this order has gone, so it is for as soon as possible now. You can pick a time again.'**
  String get scheduleRestoredGone;

  /// Tooltip on the earlier-times button in the schedule picker (0354).
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get scheduleEarlier;

  /// Tooltip on the later-times button in the schedule picker (0354).
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get scheduleLater;

  /// The chosen slot, as a time of day, under the time wheel (0354).
  ///
  /// In en, this message translates to:
  /// **'by {time}'**
  String scheduleBy(String time);

  /// How long until a slot that is under an hour away (0354).
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, one{in 1 minute} other{in {minutes} minutes}}'**
  String scheduleInMinutes(int minutes);

  /// How long until a slot half an hour away (0354). Its own key because ICU plurals take no =30 case.
  ///
  /// In en, this message translates to:
  /// **'in half an hour'**
  String get scheduleInHalfHour;

  /// How long until a slot that is hours away (0354).
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, one{in 1 hour} other{in {hours} hours}}'**
  String scheduleInHours(int hours);

  /// How long until a slot on a later day (0354).
  ///
  /// In en, this message translates to:
  /// **'{days, plural, one{in 1 day} other{in {days} days}}'**
  String scheduleInDays(int days);

  /// The line under the address in the deliver-to card when the order is for a chosen time rather than now (0352). Without it the card kept promising an ASAP arrival over a scheduled order.
  ///
  /// In en, this message translates to:
  /// **'Scheduled for {time} today'**
  String deliverToScheduledAt(String time);

  /// Shown when a cart holds a home kitchen and another shop, or another shop and a home kitchen (0344).
  ///
  /// In en, this message translates to:
  /// **'Home food comes on its own. Take the other shop out, or order from it separately.'**
  String get orderErrorOneHomeKitchen;

  /// Shown when a cart with a home kitchen asks for pickup (0352, 0359): collecting would reveal where she cooks.
  ///
  /// In en, this message translates to:
  /// **'Home food is delivered, not collected. Switch to delivery, or order from a shop that offers pickup.'**
  String get orderErrorPickupHomeKitchen;

  /// Checkout refusal place_order:slot_too_soon: the chosen time is inside scheduled_min_lead_min (0351).
  ///
  /// In en, this message translates to:
  /// **'That time is too soon now. Pick a later one - the shop needs a little notice.'**
  String get orderErrorSlotTooSoon;

  /// Checkout refusal place_order:slot_too_far: the chosen time is not today in Africa/Cairo (0351, rules-v1 Q32).
  ///
  /// In en, this message translates to:
  /// **'That time is past tonight, and a scheduled order is for today only. Pick an earlier one.'**
  String get orderErrorSlotTooFar;

  /// Checkout refusal place_order:mixed_delivery_modes: vendor fleet and Marketak fleet cannot share one order.
  ///
  /// In en, this message translates to:
  /// **'These shops can\'t be in the same order. Place them one at a time.'**
  String get orderErrorMixedDeliveryModes;

  /// Checkout refusal place_order:not_signed_in: there is no session, so nothing was placed.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to place the order.'**
  String get orderErrorNotSignedIn;

  /// Checkout refusal place_order:promo_already_used: place_order rolls the order back and the cart drops the discount.
  ///
  /// In en, this message translates to:
  /// **'This code was already used, so the order wasn\'t placed. Your cart is still here, without the discount.'**
  String get promoErrorAlreadyUsed;

  /// Checkout refusal place_order:promo_not_found.
  ///
  /// In en, this message translates to:
  /// **'That code doesn\'t exist any more, so the order wasn\'t placed. Your cart is still here, without the discount.'**
  String get promoErrorNotFound;

  /// Checkout refusal place_order:promo_exhausted: the promo hit its total limit.
  ///
  /// In en, this message translates to:
  /// **'That code has been used up, so the order wasn\'t placed. Your cart is still here, without the discount.'**
  String get promoErrorExhausted;

  /// Checkout refusal place_order:promo_not_in_period: the code expired or has not started.
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t valid right now, so the order wasn\'t placed. Your cart is still here, without the discount.'**
  String get promoErrorNotInPeriod;

  /// Checkout refusal place_order:promo_already_applied: the code was already applied to this order.
  ///
  /// In en, this message translates to:
  /// **'That code is already on this order. Your cart is still here, without the discount.'**
  String get promoErrorAlreadyApplied;

  /// Checkout refusal for any other place_order:promo_* code the map has no line for (for example invalid).
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t use that code, so the order wasn\'t placed. Your cart is still here, without the discount.'**
  String get promoErrorInvalid;

  /// Line under the cart while the cart re-reads the live menu when the screen opens, before Place order is enabled.
  ///
  /// In en, this message translates to:
  /// **'Checking prices and availability...'**
  String get cartCheckingAvailability;

  /// Line above the totals after a refresh changed the cart (a price moved, a line dropped).
  ///
  /// In en, this message translates to:
  /// **'Prices or items changed since you added them. Have a look before you order.'**
  String get cartLinesUpdated;

  /// Footer note under the place-order button.
  ///
  /// In en, this message translates to:
  /// **'Cash only. No card, no online payment.'**
  String get cashOnlyNote;

  /// Footer Call button; dials the dashboard's support number.
  ///
  /// In en, this message translates to:
  /// **'Call us'**
  String get supportCall;

  /// Footer WhatsApp button; opens the dashboard's support number.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp us'**
  String get supportWhatsApp;

  /// Empty cart state title (Ali 52390653: designed empty states).
  ///
  /// In en, this message translates to:
  /// **'Your cart is empty'**
  String get emptyCartTitle;

  /// Empty cart state message.
  ///
  /// In en, this message translates to:
  /// **'Have a look at the shops near you and add what you like.'**
  String get emptyCartMessage;

  /// Empty cart state action that returns to the home vendors list.
  ///
  /// In en, this message translates to:
  /// **'Browse shops'**
  String get browseVendors;

  /// Currency suffix for money amounts (same value as catalog's currencyEgp).
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get currencyEgp;

  /// Amount with currency label (same pattern as orders).
  ///
  /// In en, this message translates to:
  /// **'{amount} {currency}'**
  String moneyAmount(String amount, String currency);

  /// Label of the optional order-level note field on checkout (Ali, 3 Dec).
  ///
  /// In en, this message translates to:
  /// **'Special request (optional)'**
  String get specialRequestLabel;

  /// Hint inside the special request field with example instructions.
  ///
  /// In en, this message translates to:
  /// **'No spicy, extra bread, call me when you arrive'**
  String get specialRequestHint;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Delivery address'**
  String get addressTitle;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressLineLabel;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get addressPhoneLabel;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Name this address (optional)'**
  String get addressLabelOptional;

  /// Delivery address screen: heading over the floor, flat, landmark and note fields
  ///
  /// In en, this message translates to:
  /// **'Door details (optional)'**
  String get addressDetailsTitle;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Floor'**
  String get addressFloorLabel;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get addressApartmentLabel;

  /// Delivery address screen: what the building is next to
  ///
  /// In en, this message translates to:
  /// **'Landmark (what\'s it next to?)'**
  String get addressLandmarkLabel;

  /// Delivery address screen: what the rider should know at the door
  ///
  /// In en, this message translates to:
  /// **'Note for the rider (optional)'**
  String get addressNoteLabel;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Use my current location'**
  String get useMyLocation;

  /// Address screen: opens the full-screen map where the pin is placed.
  ///
  /// In en, this message translates to:
  /// **'Choose on map'**
  String get chooseOnMap;

  /// Title of the full-screen map screen.
  ///
  /// In en, this message translates to:
  /// **'Choose your address'**
  String get pinPickerTitle;

  /// Confirms the point under the pin and hands it back to the address form.
  ///
  /// In en, this message translates to:
  /// **'Use this point'**
  String get pinConfirm;

  /// The picker's state when this build has no map file at all, shown where the map would be. It says the map is missing rather than that it failed, because there is nothing to retry.
  ///
  /// In en, this message translates to:
  /// **'Your delivery spot'**
  String get pinMapEmptyTitle;

  /// The picker's map with nothing to open on: the address has no point and the phone has not said where it is. It says that instead of opening the map on a place nobody chose.
  ///
  /// In en, this message translates to:
  /// **'Where should the rider go?'**
  String get pinMapNoPointTitle;

  /// The way out of the picker when the map cannot be drawn: it closes the map and goes back to the address form, where the address is typed. Shown only in the empty and failed map states.
  ///
  /// In en, this message translates to:
  /// **'Type the address instead'**
  String get pinTypeAddress;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Location found'**
  String get locationFound;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'We can\'t find where you are. Turn on location for the app and try again.'**
  String get locationUnavailable;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Save address'**
  String get addressSave;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get addressSaving;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'The address didn\'t save. Try again.'**
  String get addressSaveFailed;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Write the address.'**
  String get addressErrorInvalidLine;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Write a phone number a rider can call.'**
  String get addressErrorInvalidPhone;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'That location isn\'t usable. Try again.'**
  String get addressErrorInvalidLocation;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'That name is too long.'**
  String get addressErrorLabelTooLong;

  /// Delivery address screen: the backend's add_address:details_too_long
  ///
  /// In en, this message translates to:
  /// **'The floor, flat, landmark or note is too long. Shorten it.'**
  String get addressErrorDetailsTooLong;

  /// Delivery address screen: the backend's add_address:too_many
  ///
  /// In en, this message translates to:
  /// **'You\'ve saved all the addresses you can. Delete one to add another.'**
  String get addressErrorTooMany;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Add a delivery address to place the order.'**
  String get addressNeedOne;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Address saved'**
  String get addressAdded;

  /// The cart button that opens the address screen when the order has no address
  ///
  /// In en, this message translates to:
  /// **'Add a delivery address'**
  String get addressAddTitle;

  /// The name saved with an address when the customer leaves the name blank
  ///
  /// In en, this message translates to:
  /// **'My address'**
  String get addressDefaultLabel;

  /// Title of the complete-profile gate reached from checkout
  ///
  /// In en, this message translates to:
  /// **'Complete your details'**
  String get profileTitle;

  /// Name field on the profile gate
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get profileNameLabel;

  /// Save button on the profile gate
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get profileSave;

  /// Shown when a profile save is refused
  ///
  /// In en, this message translates to:
  /// **'That did not save. Try again.'**
  String get profileSaveFailed;

  /// Complete-profile gate: the backend's save_profile:invalid_name
  ///
  /// In en, this message translates to:
  /// **'Your name is too long. Shorten it.'**
  String get profileErrorInvalidName;

  /// Complete-profile gate: save_profile:not_signed_in or profile_missing, add_address:not_signed_in or profile_incomplete
  ///
  /// In en, this message translates to:
  /// **'Sign in again to save your details.'**
  String get profileErrorSignInAgain;

  /// Complete-profile gate: profile_status did not answer, so nothing was sent
  ///
  /// In en, this message translates to:
  /// **'Your details aren\'t loading right now. Try again.'**
  String get profileErrorStatusFailed;

  /// Complete-profile gate: the profile half of the save landed and the address half was refused
  ///
  /// In en, this message translates to:
  /// **'Your name and phone are saved. Only the address is left.'**
  String get profileHalfSaved;

  /// Hint under the address field on the profile gate
  ///
  /// In en, this message translates to:
  /// **'The rider drives to the pin on the map. Type the address, then tap Use my current location.'**
  String get addressLocationHint;

  /// Said above the save button when the address will be saved without a point (0175): the save goes through, and this is what it costs
  ///
  /// In en, this message translates to:
  /// **'The rider won\'t get directions to your door, so they\'ll call you when they arrive.'**
  String get addressNoPointNote;

  /// Said under the street field when the lookup named the town and no street, which is the ordinary answer in Arish
  ///
  /// In en, this message translates to:
  /// **'Only the city was found at this spot. Type the street name.'**
  String get addressCityOnlyHint;

  /// Why the gate's save button is disabled
  ///
  /// In en, this message translates to:
  /// **'Enter your name to continue.'**
  String get profileNeedsName;

  /// Why the gate's save button is disabled
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number to continue.'**
  String get profileNeedsPhone;

  /// Why the gate's save button is disabled
  ///
  /// In en, this message translates to:
  /// **'Enter the address to continue.'**
  String get profileNeedsAddress;

  /// Line under an applied promo code, showing the backend's discount
  ///
  /// In en, this message translates to:
  /// **'{amount} EGP off your order'**
  String promoDiscountLine(String amount);

  /// Checkout choice: the order comes to the address
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get fulfilmentDelivery;

  /// Checkout choice: the customer collects from the branch
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get fulfilmentPickup;

  /// Label over the branch name on the pickup card
  ///
  /// In en, this message translates to:
  /// **'Pick up from'**
  String get pickupPointLabel;

  /// Why the pickup choice is disabled: multi-vendor cart
  ///
  /// In en, this message translates to:
  /// **'Pickup is from one shop at a time. Take the other shops out of the cart.'**
  String get pickupBlockedOneVendor;

  /// Why the pickup choice is disabled: no active branch
  ///
  /// In en, this message translates to:
  /// **'This shop has nowhere to collect from yet.'**
  String get pickupBlockedNoBranch;

  /// Payment row on a pickup order: the only v1 method
  ///
  /// In en, this message translates to:
  /// **'Cash at the branch'**
  String get cashAtBranch;

  /// Payment row hint on a pickup order
  ///
  /// In en, this message translates to:
  /// **'Pay when you collect your order'**
  String get payAtBranch;

  /// Snackbar after Order again when some items could not be added.
  ///
  /// In en, this message translates to:
  /// **'Some items are no longer available. {count, plural, =1{1 item was left out.} other{{count} items were left out.}}'**
  String reorderSkipped(int count);

  /// Snackbar when Order again could add nothing.
  ///
  /// In en, this message translates to:
  /// **'None of those items are available right now.'**
  String get reorderNothing;

  /// Snackbar after Order again when the past order had more vendors than the cart may hold. Separate from reorderSkipped: the item is still on the menu, the cart just cannot take that many shops.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}} stayed out: a cart holds up to {max, plural, =1{1 shop} other{{max} shops}}.'**
  String reorderSkippedVendors(int count, int max);

  /// Title of the sheet that picks the address this order goes to
  ///
  /// In en, this message translates to:
  /// **'Choose the delivery address'**
  String get addressPickerTitle;

  /// Address sheet when the customer has no saved address
  ///
  /// In en, this message translates to:
  /// **'No saved address yet. Add one to place the order.'**
  String get addressPickerEmpty;

  /// Checkout address step: the saved addresses could not be read
  ///
  /// In en, this message translates to:
  /// **'Your saved addresses aren\'t showing right now.'**
  String get addressesLoadFailed;

  /// Checkout address step: read the saved addresses again
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get addressesRetry;

  /// Address sheet action that opens the address form
  ///
  /// In en, this message translates to:
  /// **'Add a new address'**
  String get addNewAddress;

  /// Badge on the address orders use when none is picked
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get addressIsDefault;

  /// Checkout refusal: place_order could not find the picked address
  ///
  /// In en, this message translates to:
  /// **'The address you picked is no longer saved. Choose another one.'**
  String get orderErrorAddressNotFound;

  /// Checkout refusal: place_order:address_no_location / quote_cart:no_location, the address was saved without a point (0175)
  ///
  /// In en, this message translates to:
  /// **'This address can\'t be delivered to as it is. Put its pin on the map, or pick another address.'**
  String get orderErrorAddressNoPoint;

  /// Checkout refusal: the chosen options are no longer valid
  ///
  /// In en, this message translates to:
  /// **'This item\'s choices changed. Check the item and try again.'**
  String get orderErrorOptionsInvalid;

  /// Checkout refusal: a chosen option is unavailable
  ///
  /// In en, this message translates to:
  /// **'One of the choices on this item is sold out. Pick another one.'**
  String get orderErrorOptionUnavailable;

  /// The summary card title with the number of items (Ali's reference, 17 Dec).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Order Summary (1 item)} other{Order Summary ({count} items)}}'**
  String orderSummaryWithCount(int count);

  /// Title of the sheet that lists the order's lines.
  ///
  /// In en, this message translates to:
  /// **'What\'s in your order'**
  String get orderSummaryDetails;

  /// Accessibility label of the info button on the summary card.
  ///
  /// In en, this message translates to:
  /// **'Show the items'**
  String get orderSummaryShowItems;

  /// The summary card while the server prices the order.
  ///
  /// In en, this message translates to:
  /// **'Working out your total...'**
  String get pricingWaiting;

  /// The summary and the bottom bar when the price read failed; Place order waits.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t get your total just now. Check your connection and try again.'**
  String get pricingFailed;

  /// Button that reads the price again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get pricingRetry;

  /// Promo code card title.
  ///
  /// In en, this message translates to:
  /// **'Promo code'**
  String get promoCodeTitle;

  /// Promo code card hint under the title.
  ///
  /// In en, this message translates to:
  /// **'Have a code? Enter it here'**
  String get promoCodeSubtitle;

  /// Closes the promo field without applying anything.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get promoCodeCancel;

  /// Title of the note sheet.
  ///
  /// In en, this message translates to:
  /// **'Special request'**
  String get specialRequestTitle;

  /// The special request row's hint before a note is written.
  ///
  /// In en, this message translates to:
  /// **'Add a note for the shop or the rider'**
  String get specialRequestSubtitle;

  /// Saves the special request note onto the order.
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get specialRequestSave;

  /// Section title above the payment method.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get paymentMethodTitle;

  /// The free-cancel promise on the cart (0363): an order is cancellable until a shop accepts it, so the promise is a moment rather than a window in minutes.
  ///
  /// In en, this message translates to:
  /// **'Cancel free until the shop accepts'**
  String get freeCancelUntilAccepted;

  /// Place order button while there is no price to show.
  ///
  /// In en, this message translates to:
  /// **'Confirm order'**
  String get placeOrderPlain;

  /// Checkout refusal place_order:profile_incomplete.
  ///
  /// In en, this message translates to:
  /// **'We still need your name and mobile number before this order can go through.'**
  String get orderErrorProfileIncomplete;

  /// Checkout refusal place_order:invalid_fulfilment.
  ///
  /// In en, this message translates to:
  /// **'Choose delivery or pickup for this order, then try again.'**
  String get orderErrorInvalidFulfilment;

  /// Checkout refusal place_order:invalid_lines.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t read your cart, so nothing was ordered. Check the items and place the order again.'**
  String get orderErrorInvalidLines;

  /// Checkout refusal place_order:note_too_long (orders.note, 0232).
  ///
  /// In en, this message translates to:
  /// **'Your special request is too long. Shorten it and try again.'**
  String get orderErrorNoteTooLong;

  /// Checkout refusal place_order:invalid_idempotency_key.
  ///
  /// In en, this message translates to:
  /// **'That tap didn\'t go through, and nothing was ordered. Tap confirm again.'**
  String get orderErrorInvalidIdempotencyKey;

  /// Checkout refusal place_order:pickup_one_vendor.
  ///
  /// In en, this message translates to:
  /// **'Pickup is from one shop at a time. Take the other shops out to collect this order.'**
  String get orderErrorPickupOneVendor;

  /// Cart line stepper: names the plus button, with the item it changes.
  ///
  /// In en, this message translates to:
  /// **'Add another {item}'**
  String cartLineAddAnother(String item);

  /// Cart line stepper: names the minus button, with the item it changes.
  ///
  /// In en, this message translates to:
  /// **'Remove one {item}'**
  String cartLineRemoveOne(String item);

  /// The control that empties the whole cart (Ali, 27 Dec).
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearCart;

  /// The question before the whole cart is emptied.
  ///
  /// In en, this message translates to:
  /// **'Empty the cart?'**
  String get emptyCartConfirmTitle;

  /// Confirms emptying the whole cart.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get emptyCartConfirmAction;

  /// Leaves the cart exactly as it was.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelAction;

  /// The question under the title; the count is the units in the cart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item will be removed.} other{{count} items will be removed.}}'**
  String emptyCartConfirmBody(int count);

  /// The cart could not be written to the device, so the copy on the phone is out of date.
  ///
  /// In en, this message translates to:
  /// **'Your cart didn\'t save on this phone. It may come back next time you open the app.'**
  String get cartNotSavedOnDevice;

  /// Writes the cart to the device again after a failed write.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get cartNotSavedRetry;

  /// Shown under the map when the point the customer holds - the phone's fix, a saved point, or a spot they tapped - is on ground the map file does not cover, so the point cannot be confirmed. Short: the map's own notice says why the ground is missing.
  ///
  /// In en, this message translates to:
  /// **'That spot is off the map. Move the pin closer to your street.'**
  String get pinOutsideMap;

  /// Quote refusal quote_cart:not_signed_in (0359): the session ended before the cart was priced.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to see your total.'**
  String get quoteErrorSignedOut;

  /// Quote refusal with a code this build does not know: the server answered, so the connection is not the problem.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t get your total just now. Try again in a moment.'**
  String get quoteRefusedUnknown;

  /// Address save refusal add_address:profile_incomplete (0175): the customer has no users row to attach the address to.
  ///
  /// In en, this message translates to:
  /// **'Your details aren\'t saved yet, so this address can\'t be saved. Add your name and number first.'**
  String get addressErrorProfileIncomplete;

  /// Promo Apply refusal price_cart_promo not_found (0029).
  ///
  /// In en, this message translates to:
  /// **'That code doesn\'t exist. Check it and try again.'**
  String get promoCodeNotFound;

  /// Promo Apply refusal price_cart_promo not_in_period (0029).
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t valid right now.'**
  String get promoCodeNotInPeriod;

  /// Promo Apply refusal price_cart_promo already_used (0029).
  ///
  /// In en, this message translates to:
  /// **'You\'ve already used this code.'**
  String get promoCodeAlreadyUsed;

  /// Promo Apply refusal price_cart_promo exhausted (0029).
  ///
  /// In en, this message translates to:
  /// **'That code has been used up.'**
  String get promoCodeExhausted;

  /// Promo Apply refusal price_cart_promo not_signed_in (0044).
  ///
  /// In en, this message translates to:
  /// **'Sign in again to use a code.'**
  String get promoCodeSignedOut;

  /// Quote refusal quote_cart:item_unavailable (0359). The cart is not changed by a refusal, so the line does not claim it was.
  ///
  /// In en, this message translates to:
  /// **'One of your items isn\'t available right now. Check the items and try again.'**
  String get quoteErrorItemUnavailable;

  /// Quote refusal quote_cart:invalid_lines (0359): no order was placed, so nothing is asked to be placed again.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t read your cart. Check the items and try again.'**
  String get quoteErrorInvalidLines;

  /// Quote refusal quote_cart:no_location (0359). The server raises it for the address OR the shop branch and does not say which, so the line names both.
  ///
  /// In en, this message translates to:
  /// **'We can\'t deliver this order yet: the address or the shop has no spot on the map. Try another address, or tell us and we\'ll check the shop\'s side.'**
  String get quoteErrorNoPoint;

  /// Address save refused by a table rule that is not the line rule (0156, 0173, 0175): nothing the customer typed is wrong.
  ///
  /// In en, this message translates to:
  /// **'This address can\'t be saved right now. Tell us and we\'ll sort it out.'**
  String get addressErrorBlocked;

  /// Promo Apply: the price call threw, so the code was never checked.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t check that code just now. Try again in a moment.'**
  String get promoCheckFailed;

  /// Promo Apply while the cart has no price: why the button is not available.
  ///
  /// In en, this message translates to:
  /// **'You can add a code once your total is ready.'**
  String get promoNeedsPrice;

  /// Profile gate: save_profile:profile_missing (0039). The customer is signed in but has no users row, so signing in again recreates it.
  ///
  /// In en, this message translates to:
  /// **'Your account details are missing. Sign out and sign in again.'**
  String get profileErrorNoAccount;

  /// Quote refusal: the address the cart named is gone. The cart re-reads the book, so the picker is accurate and adding one is a real option.
  ///
  /// In en, this message translates to:
  /// **'The address this order was going to is no longer saved. Choose another address, or add one.'**
  String get quoteErrorAddressGone;

  /// Checkout confirm step, under the delivery time: the kitchen's prep time runs past the shop's closing time for this order. The same sentence the vendor page says, in the same quiet voice: nothing is refused and the customer can place the order (Ali, 29 Dec 2026).
  ///
  /// In en, this message translates to:
  /// **'This shop needs {prep, plural, one{1 minute} other{{prep} minutes}} and closes in {left, plural, one{1 minute} other{{left} minutes}}'**
  String checkoutPrepPastClose(int prep, int left);

  /// Refusal weight_amount_required (0369): a weighed line reached the server with no amount on it.
  ///
  /// In en, this message translates to:
  /// **'Choose how much of this item you want, then try again.'**
  String get orderErrorWeightAmountRequired;

  /// Refusal weight_amount_invalid (0369): the amount is not one of the shop's weight_options rows.
  ///
  /// In en, this message translates to:
  /// **'The amount on that line is not one this shop sells. Pick another amount.'**
  String get orderErrorWeightAmountInvalid;

  /// Refusal weight_price_missing (0369): a weighed item with no price_per_kg. The shop has to set one.
  ///
  /// In en, this message translates to:
  /// **'This shop has not set a price per kilo for this item, so it cannot be sold yet.'**
  String get orderErrorWeightPriceMissing;

  /// The amount a cart line is for, in grams.
  ///
  /// In en, this message translates to:
  /// **'{value} g'**
  String cartLineWeightGrams(String value);

  /// The amount a cart line is for, in whole kilos.
  ///
  /// In en, this message translates to:
  /// **'{value} kg'**
  String cartLineWeightKilograms(String value);

  /// No description provided for @cartWeightAmountGone.
  ///
  /// In en, this message translates to:
  /// **'The amount you chose is no longer sold.'**
  String get cartWeightAmountGone;
}

class _CartLocalizationsDelegate
    extends LocalizationsDelegate<CartLocalizations> {
  const _CartLocalizationsDelegate();

  @override
  Future<CartLocalizations> load(Locale locale) {
    return SynchronousFuture<CartLocalizations>(
      lookupCartLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_CartLocalizationsDelegate old) => false;
}

CartLocalizations lookupCartLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return CartLocalizationsAr();
    case 'en':
      return CartLocalizationsEn();
  }

  throw FlutterError(
    'CartLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
