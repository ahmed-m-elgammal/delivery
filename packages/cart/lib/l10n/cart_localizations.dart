import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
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

  /// Cancel policy note above the place-order button.
  ///
  /// In en, this message translates to:
  /// **'Free cancel for 5 minutes, or until the vendor accepts.'**
  String get freeCancelNote;

  /// Place order button with the grand total (tasks 5.9).
  ///
  /// In en, this message translates to:
  /// **'Place order · {total}'**
  String placeOrder(String total);

  /// Success state title after the order is placed (tasks 5.9; tracking screen is tasks 5.12).
  ///
  /// In en, this message translates to:
  /// **'Order placed!'**
  String get orderPlacedTitle;

  /// Success state message; the order number arrives pre-formatted via AppNumberFormat.digitsOf (Western digits in both languages).
  ///
  /// In en, this message translates to:
  /// **'The vendor will confirm your order shortly. Order number: {orderNumber}.'**
  String orderPlacedMessage(String orderNumber);

  /// Success state action that opens order tracking (tasks 5.12).
  ///
  /// In en, this message translates to:
  /// **'Track your order'**
  String get orderPlacedTrack;

  /// Inline error above the Place order button when placement fails; the button stays usable (same copy pattern as loadError).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t place your order. Please try again.'**
  String get orderPlaceFailed;

  /// Checkout refusal place_order:vendor_busy: the vendor is too busy to take the order.
  ///
  /// In en, this message translates to:
  /// **'The vendor is busy right now, so the order wasn\'t sent. Try again in a little while.'**
  String get orderErrorVendorBusy;

  /// Footer note under the place-order button.
  ///
  /// In en, this message translates to:
  /// **'Cash only. No card, no online payment.'**
  String get cashOnlyNote;

  /// Footer help line (tasks 5.13: help always reachable).
  ///
  /// In en, this message translates to:
  /// **'Need help? WhatsApp us'**
  String get needHelpWhatsApp;

  /// Empty cart state title (Ali 52390653: designed empty states).
  ///
  /// In en, this message translates to:
  /// **'Your cart is empty'**
  String get emptyCartTitle;

  /// Empty cart state message.
  ///
  /// In en, this message translates to:
  /// **'Browse vendors near you and add items to your cart.'**
  String get emptyCartMessage;

  /// Empty cart state action that returns to the home vendors list.
  ///
  /// In en, this message translates to:
  /// **'Browse vendors'**
  String get browseVendors;

  /// Dashed map placeholder caption (wireframe 3-checkout) until the location module lands.
  ///
  /// In en, this message translates to:
  /// **'map · dropped pin'**
  String get mapPlaceholder;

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

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Use my current location'**
  String get useMyLocation;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Location found'**
  String get locationFound;

  /// Delivery address screen
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location. Check that location is on and allow the app to use it.'**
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

  /// Hint under the address field on the profile gate
  ///
  /// In en, this message translates to:
  /// **'The rider follows your current location, so type the address and then tap Use my current location.'**
  String get addressLocationHint;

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

  /// Why the gate's save button is disabled
  ///
  /// In en, this message translates to:
  /// **'Add your current location to continue.'**
  String get profileNeedsLocation;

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
  /// **'Pickup is one branch at a time. Your cart has more than one vendor.'**
  String get pickupBlockedOneVendor;

  /// Why the pickup choice is disabled: no active branch
  ///
  /// In en, this message translates to:
  /// **'This vendor has no branch to collect from yet.'**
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
