import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'orders_localizations_ar.dart';
import 'orders_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of OrdersLocalizations
/// returned by `OrdersLocalizations.of(context)`.
///
/// Applications need to include `OrdersLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/orders_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: OrdersLocalizations.localizationsDelegates,
///   supportedLocales: OrdersLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the OrdersLocalizations.supportedLocales
/// property.
abstract class OrdersLocalizations {
  OrdersLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static OrdersLocalizations of(BuildContext context) {
    return Localizations.of<OrdersLocalizations>(context, OrdersLocalizations)!;
  }

  static const LocalizationsDelegate<OrdersLocalizations> delegate =
      _OrdersLocalizationsDelegate();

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

  /// Which bag the tracking headline names, when the order's parts are on different steps.
  ///
  /// In en, this message translates to:
  /// **'About your {vendor} bag'**
  String headlineBagNote(String vendor);

  /// Active order card title
  ///
  /// In en, this message translates to:
  /// **'Order #{orderId} · {status}'**
  String activeOrderTitle(String orderId, String status);

  /// Active order card meta line
  ///
  /// In en, this message translates to:
  /// **'{vendors} · {items} · {payment}'**
  String activeOrderMeta(String vendors, String items, String payment);

  /// Active order card action
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get track;

  /// Last order card title
  ///
  /// In en, this message translates to:
  /// **'Your last order'**
  String get lastOrderTitle;

  /// Last order card meta line
  ///
  /// In en, this message translates to:
  /// **'{vendor} · {items} · {total} {currency}'**
  String lastOrderMeta(
    String vendor,
    String items,
    String total,
    String currency,
  );

  /// Last order delivered date line
  ///
  /// In en, this message translates to:
  /// **'Delivered {date}'**
  String lastOrderDelivered(String date);

  /// Currency label for Egyptian pounds
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get currencyEgp;

  /// Home error state message
  ///
  /// In en, this message translates to:
  /// **'Your orders aren\'t showing right now. Try again.'**
  String get loadError;

  /// Error state title when the load failed for lack of a connection (tasks 5.21)
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Check your connection.'**
  String get offlineError;

  /// Retry button on the error and offline states
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Orders screen title
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get ordersTitle;

  /// Orders filter chip
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// Orders filter chip
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filterActive;

  /// Orders filter chip and past order status pill
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get filterDelivered;

  /// Past orders section label
  ///
  /// In en, this message translates to:
  /// **'PAST ORDERS'**
  String get pastOrdersTitle;

  /// Under the active order's meta line: how many bags of a multi-vendor order have arrived while the rest is still on its way.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} bags arrived'**
  String activeOrderBagsArrived(String done, String total);

  /// Past order card meta line
  ///
  /// In en, this message translates to:
  /// **'{date} · {items} · {total} {currency}'**
  String pastOrderMeta(
    String date,
    String items,
    String total,
    String currency,
  );

  /// Past order card meta line for an order that came from more than one vendor, so the row says how many kitchens it came from
  ///
  /// In en, this message translates to:
  /// **'{date} · {vendors} · {items} · {total} {currency}'**
  String pastOrderMetaWithVendors(
    String date,
    String vendors,
    String items,
    String total,
    String currency,
  );

  /// Past order card action (Ali 52366683: lives on Orders)
  ///
  /// In en, this message translates to:
  /// **'Order again'**
  String get orderAgain;

  /// Past order card: why Order again is disabled for this order (Ali 61983027)
  ///
  /// In en, this message translates to:
  /// **'This order can\'t be reordered.'**
  String get orderAgainUnavailable;

  /// Orders empty state title
  ///
  /// In en, this message translates to:
  /// **'No orders yet'**
  String get emptyOrdersTitle;

  /// Orders empty state message
  ///
  /// In en, this message translates to:
  /// **'Your orders will show up here'**
  String get emptyOrdersMessage;

  /// No description provided for @filteredEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching orders'**
  String get filteredEmptyTitle;

  /// No description provided for @filteredEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Try a different filter.'**
  String get filteredEmptyMessage;

  /// No description provided for @filteredEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Show all orders'**
  String get filteredEmptyAction;

  /// Orders empty state action, routes to home
  ///
  /// In en, this message translates to:
  /// **'Make your first order'**
  String get emptyOrdersAction;

  /// Amount with currency label
  ///
  /// In en, this message translates to:
  /// **'{amount} {currency}'**
  String moneyAmount(String amount, String currency);

  /// Guest-state title on the orders tab (Ali 52467270)
  ///
  /// In en, this message translates to:
  /// **'Sign in to see your orders'**
  String get guestOrdersTitle;

  /// Guest-state message on the orders tab
  ///
  /// In en, this message translates to:
  /// **'Your active and past orders live here'**
  String get guestOrdersMessage;

  /// Sign-in call to action on guest states
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// Active order status label
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get orderStatusPreparing;

  /// Active order status label
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get orderStatusOnTheWay;

  /// Order status label
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get orderStatusDelivered;

  /// Payment method label
  ///
  /// In en, this message translates to:
  /// **'cash on delivery'**
  String get paymentCashOnDelivery;

  /// Label over the note the customer wrote on their order, shown back on the tracking screen
  ///
  /// In en, this message translates to:
  /// **'Your note'**
  String get orderNoteLabel;

  /// The time a scheduled order is for, on the tracking screen (0352). The time is the app's own clock format.
  ///
  /// In en, this message translates to:
  /// **'For {time}'**
  String scheduledFor(String time);

  /// Tracking app bar title (wireframe 4-tracking); the order id is verbatim Latin per the current app convention (N5 with Ali).
  ///
  /// In en, this message translates to:
  /// **'Order #{orderId}'**
  String trackingTitle(String orderId);

  /// Help pill on the tracking app bar (tasks 5.13).
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpLabel;

  /// Label of the ETA row (Q-J rule pending; fixture value).
  ///
  /// In en, this message translates to:
  /// **'Estimated time'**
  String get estimatedTimeLabel;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Placed'**
  String get stepPlaced;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get stepAccepted;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get stepPreparing;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get stepReady;

  /// Tracking step label for a pickup order that is ready at the branch.
  ///
  /// In en, this message translates to:
  /// **'Ready for pickup'**
  String get stepReadyForPickup;

  /// Tracking step label for a pickup order the customer has collected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get stepCollected;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get stepPickedUp;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get stepOnTheWay;

  /// Tracking step label.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get stepDelivered;

  /// Marker under the current step time.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get nowLabel;

  /// Row that opens the item breakdown (drill-down is a follow-up).
  ///
  /// In en, this message translates to:
  /// **'Items and total'**
  String get itemsAndTotal;

  /// Cancel row title.
  ///
  /// In en, this message translates to:
  /// **'Cancel order'**
  String get cancelOrder;

  /// Cancel row explainer when a shop has accepted the order (0363): cancellation has become a support conversation, so the row says who closed it rather than naming a clock.
  ///
  /// In en, this message translates to:
  /// **'The shop has your order. To cancel, message us.'**
  String get cancelUnavailable;

  /// Cancel row explainer when a rider is carrying the food (0363): the shop is not the reason the cancel is closed there, so the row names the bag in the rider's hands. Same shape and the same closing clause as cancelUnavailable, which stays for a shop's acceptance.
  ///
  /// In en, this message translates to:
  /// **'The order is on its way. To cancel, message us.'**
  String get cancelUnavailableOnItsWay;

  /// Cancel row explainer while cancel is open (0363): the order is cancellable until a shop accepts it, so the row promises that moment instead of a number of minutes.
  ///
  /// In en, this message translates to:
  /// **'Cancel free until the shop accepts'**
  String get cancelFreeUntilAccepted;

  /// Call button on the order screens (tasks 5.13); dials the dashboard's support number.
  ///
  /// In en, this message translates to:
  /// **'Call us'**
  String get supportCall;

  /// WhatsApp button on the order screens (tasks 5.13); opens the dashboard's support number with the order number in the message.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp us'**
  String get supportWhatsApp;

  /// Vendor part card meta: items and the part subtotal (tasks 5.12).
  ///
  /// In en, this message translates to:
  /// **'{items} · {total}'**
  String partMeta(String items, String total);

  /// Vendor count with plural forms
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{countText} shop} other{{countText} shops}}'**
  String vendorCountLabel(int count, String countText);

  /// Item count with plural forms
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{countText} item} other{{countText} items}}'**
  String itemCountLabel(int count, String countText);

  /// Tracking step label (cancel kind).
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get stepCancelled;

  /// Tracking step label (reject kind).
  ///
  /// In en, this message translates to:
  /// **'Not accepted by the shop'**
  String get stepRejected;

  /// Cancel confirmation title.
  ///
  /// In en, this message translates to:
  /// **'Cancel this order?'**
  String get cancelConfirmTitle;

  /// Cancel confirmation body (no partial cancel, rules-v1 6.1).
  ///
  /// In en, this message translates to:
  /// **'The whole order is cancelled, for every shop.'**
  String get cancelConfirmBody;

  /// Cancel confirmation action.
  ///
  /// In en, this message translates to:
  /// **'Cancel order'**
  String get cancelConfirmYes;

  /// Cancel confirmation dismiss.
  ///
  /// In en, this message translates to:
  /// **'Keep order'**
  String get cancelConfirmNo;

  /// Inline error when the cancel call fails.
  ///
  /// In en, this message translates to:
  /// **'We can\'t tell yet whether that went through. Open the order again to see where it stands before you assume it\'s cancelled.'**
  String get cancelFailed;

  /// Prefilled WhatsApp text for Help (rules-v1 6.2).
  ///
  /// In en, this message translates to:
  /// **'Hi, I need help with order #{orderId}'**
  String helpWhatsAppMessage(String orderId);

  /// Tracking empty state title.
  ///
  /// In en, this message translates to:
  /// **'No live order'**
  String get trackingEmptyTitle;

  /// Tracking empty state message.
  ///
  /// In en, this message translates to:
  /// **'Your live order shows up here'**
  String get trackingEmptyMessage;

  /// Tracking empty state action.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get trackingEmptyAction;

  /// The step a part ends at when the customer refused the food (0212).
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get stepRefused;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'Wrong item'**
  String get refusalReasonWrongItem;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'An item was missing'**
  String get refusalReasonMissingItem;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'The food was damaged'**
  String get refusalReasonDamaged;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'Cold, or not as described'**
  String get refusalReasonColdOrNotAsDescribed;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'Late past the promised time'**
  String get refusalReasonLatePastPromise;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'You changed your mind'**
  String get refusalReasonChangedMind;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'No answer at the door'**
  String get refusalReasonNoAnswer;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'Wrong address'**
  String get refusalReasonWrongAddress;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'The rider never arrived'**
  String get refusalReasonRiderNeverArrived;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'Refused: {reason}'**
  String partRefusedReason(String reason);

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'You were not charged for this part.'**
  String get partRefusedNoCharge;

  /// The customer refused part of their order (0212).
  ///
  /// In en, this message translates to:
  /// **'You were charged {amount} for this part.'**
  String partRefusedCharged(String amount);

  /// The tracking card that says what cash to have ready for the rider.
  ///
  /// In en, this message translates to:
  /// **'Cash at the door'**
  String get cashAtTheDoorTitle;

  /// The order's items total on the cash card.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get cashItemsLabel;

  /// The delivery fee on the cash card.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get cashDeliveryLabel;

  /// The order's own discount on the cash card.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get cashDiscountLabel;

  /// Label over the row of cash amounts the customer might hand over.
  ///
  /// In en, this message translates to:
  /// **'Paying with'**
  String get cashPayingWith;

  /// The chip for paying the exact total, so no change comes back.
  ///
  /// In en, this message translates to:
  /// **'Exact'**
  String get cashExact;

  /// The line that tells the customer to check the bag before paying the rider.
  ///
  /// In en, this message translates to:
  /// **'Check the bag before you pay. If something\'s missing or wrong, refuse it and don\'t pay for it.'**
  String get cashCheckBag;

  /// The cash line: the note the customer hands over. It names no change.
  ///
  /// In en, this message translates to:
  /// **'Have {amount} ready.'**
  String cashHaveAmount(String amount);

  /// The tracking card for a pickup order: paid at the branch.
  ///
  /// In en, this message translates to:
  /// **'Cash at the branch'**
  String get cashAtBranchTitle;

  /// The line under a pickup order's total.
  ///
  /// In en, this message translates to:
  /// **'Pay when you collect your order'**
  String get cashPayAtBranch;

  /// One shop refused the order: who, and that the part is off the order. No amount.
  ///
  /// In en, this message translates to:
  /// **'{shop} didn\'t accept. That part is off your order.'**
  String trackingShopRefusedOne(String shop);

  /// More than one shop refused: who, and that those parts are off the order. No amount.
  ///
  /// In en, this message translates to:
  /// **'{shops} didn\'t accept. Those parts are off your order.'**
  String trackingShopRefusedMany(String shops);

  /// A part that ended some other way and is not coming: which shop.
  ///
  /// In en, this message translates to:
  /// **'{shop} isn\'t coming.'**
  String trackingNotComingOne(String shop);

  /// More than one part that ended some other way and is not coming.
  ///
  /// In en, this message translates to:
  /// **'{shops} aren\'t coming.'**
  String trackingNotComingMany(String shops);

  /// The customer refused the food at the door: one shop or several, named. No amount.
  ///
  /// In en, this message translates to:
  /// **'You refused delivery from {shops}.'**
  String trackingYouRefused(String shops);

  /// Separates the names in a list of shops, before the last one.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;

  /// Joins the last shop's name to the list, with a space before it.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get listAndLast;
}

class _OrdersLocalizationsDelegate
    extends LocalizationsDelegate<OrdersLocalizations> {
  const _OrdersLocalizationsDelegate();

  @override
  Future<OrdersLocalizations> load(Locale locale) {
    return SynchronousFuture<OrdersLocalizations>(
      lookupOrdersLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_OrdersLocalizationsDelegate old) => false;
}

OrdersLocalizations lookupOrdersLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return OrdersLocalizationsAr();
    case 'en':
      return OrdersLocalizationsEn();
  }

  throw FlutterError(
    'OrdersLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
