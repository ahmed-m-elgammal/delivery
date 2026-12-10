import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'rider_localizations_ar.dart';
import 'rider_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RiderLocalizations
/// returned by `RiderLocalizations.of(context)`.
///
/// Applications need to include `RiderLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/rider_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RiderLocalizations.localizationsDelegates,
///   supportedLocales: RiderLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RiderLocalizations.supportedLocales
/// property.
abstract class RiderLocalizations {
  RiderLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RiderLocalizations of(BuildContext context) {
    return Localizations.of<RiderLocalizations>(context, RiderLocalizations)!;
  }

  static const LocalizationsDelegate<RiderLocalizations> delegate =
      _RiderLocalizationsDelegate();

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

  /// Rider home app bar title, the Now tab
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get riderHomeTitle;

  /// Rider home app bar title while the money tab is showing
  ///
  /// In en, this message translates to:
  /// **'My money'**
  String get riderDoneTitle;

  /// Rider home when nothing is assigned
  ///
  /// In en, this message translates to:
  /// **'No orders assigned'**
  String get riderHomeEmptyTitle;

  /// Rider home empty state hint
  ///
  /// In en, this message translates to:
  /// **'When your market assigns you an order, it shows up here.'**
  String get riderHomeEmptyMessage;

  /// Rider home sign out action
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderSignOut;

  /// Shown while the app checks the rider role after sign-in
  ///
  /// In en, this message translates to:
  /// **'Checking your account'**
  String get riderCheckingAccount;

  /// Order code on a rider card
  ///
  /// In en, this message translates to:
  /// **'Order {number}'**
  String riderOrderNumber(String number);

  /// Order step: the system accepted a part with nothing to prepare, so the rider can collect it now
  ///
  /// In en, this message translates to:
  /// **'Ready to collect'**
  String get riderStatusAccepted;

  /// Order step: the bag is ready at the vendor
  ///
  /// In en, this message translates to:
  /// **'Ready for pickup'**
  String get riderStatusReady;

  /// Order step: the rider has the bag
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get riderStatusPickedUp;

  /// Order step: on the way to the customer
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get riderStatusOnTheWay;

  /// Order step the app has no label for
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get riderStatusOther;

  /// Terminal status on a history row: the order was delivered
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get riderStatusDelivered;

  /// Terminal status on a history row: the order was cancelled
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get riderStatusCancelled;

  /// Terminal status on a history row: the vendor rejected the order
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get riderStatusRejected;

  /// Time since the bag was ready, under a minute
  ///
  /// In en, this message translates to:
  /// **'Ready just now'**
  String get riderReadyJustNow;

  /// Time since the order was ready; duration is a minutes or hours phrase
  ///
  /// In en, this message translates to:
  /// **'Ready {duration} ago'**
  String riderReadyAgo(String duration);

  /// A number of minutes, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String riderDurationMinutes(int count);

  /// A number of hours, spelled out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String riderDurationHours(int count);

  /// Joins an hours phrase and a minutes phrase
  ///
  /// In en, this message translates to:
  /// **'{first} and {second}'**
  String riderDurationAnd(String first, String second);

  /// Money amount with currency
  ///
  /// In en, this message translates to:
  /// **'{amount} EGP'**
  String riderAmountEgp(String amount);

  /// Rider home error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your orders.'**
  String get riderLoadError;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderRetry;

  /// Banner above the list when a refresh failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. The times below may be out of date.'**
  String get riderStaleNotice;

  /// Shown to a non-rider that reaches the rider home
  ///
  /// In en, this message translates to:
  /// **'This account isn\'t a rider'**
  String get riderNotARiderTitle;

  /// Hint for a non-rider
  ///
  /// In en, this message translates to:
  /// **'Sign out and sign in with a rider account. If that\'s wrong, contact Marketak support.'**
  String get riderNotARiderMessage;

  /// Card line when the backend has no ready time
  ///
  /// In en, this message translates to:
  /// **'Ready time unknown'**
  String get riderReadyUnknown;

  /// Button on the not-a-rider screen
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get riderNotARiderAction;

  /// Rider home when there is no session
  ///
  /// In en, this message translates to:
  /// **'You\'re signed out'**
  String get riderSignedOutTitle;

  /// Hint when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in again to see your orders.'**
  String get riderSignedOutMessage;

  /// Button when signed out
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get riderSignedOutAction;

  /// Section: vendor and branch
  ///
  /// In en, this message translates to:
  /// **'Pick up from'**
  String get riderVendorSection;

  /// Section: customer
  ///
  /// In en, this message translates to:
  /// **'Deliver to'**
  String get riderCustomerSection;

  /// The floor of the drop, from the address the customer typed (0156)
  ///
  /// In en, this message translates to:
  /// **'Floor {value}'**
  String riderAddressFloor(String value);

  /// The flat of the drop, from the address the customer typed (0156)
  ///
  /// In en, this message translates to:
  /// **'Flat {value}'**
  String riderAddressApartment(String value);

  /// Section: items in this order
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get riderItemsSection;

  /// Button: call the customer
  ///
  /// In en, this message translates to:
  /// **'Call customer'**
  String get riderCallCustomer;

  /// Button: call the vendor branch
  ///
  /// In en, this message translates to:
  /// **'Call branch'**
  String get riderCallBranch;

  /// Button: open the stop's own pin in the device maps app
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get riderDirections;

  /// Button: no pin for this stop, so open the maps app searching the text address
  ///
  /// In en, this message translates to:
  /// **'Find address'**
  String get riderFindAddress;

  /// One item line: quantity and name
  ///
  /// In en, this message translates to:
  /// **'{quantity} × {name}'**
  String riderItemLine(String quantity, String name);

  /// Label above the cash amount the rider collects
  ///
  /// In en, this message translates to:
  /// **'You collect from the customer'**
  String get riderCashToCollect;

  /// Delivery fee line, amount already formatted
  ///
  /// In en, this message translates to:
  /// **'Delivery fee to the company {amount}'**
  String riderDeliveryFee(String amount);

  /// Label above the food cash when the server cannot name the total yet
  ///
  /// In en, this message translates to:
  /// **'Food cash'**
  String get riderFoodCash;

  /// Another part of the order could be delivered first and take the delivery fee, so this card names no total
  ///
  /// In en, this message translates to:
  /// **'Delivery fee to the company {amount}, collected with the first part delivered.'**
  String riderFeeWithFirst(String amount);

  /// Delivered confirmation when the server has no total: food and fee as two amounts
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {food} for the food. Take the delivery fee {fee} too, unless it was already collected on this order. This can\'t be undone.'**
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee);

  /// Explains the delivery fee is not repeated on each bag
  ///
  /// In en, this message translates to:
  /// **'Not your money. You collect it once per order.'**
  String get riderDeliveryFeeNote;

  /// The order's delivery fee was already recorded
  ///
  /// In en, this message translates to:
  /// **'The delivery fee was already collected on this order.'**
  String get riderDeliveryFeeCollected;

  /// Next-step button when the bag is ready
  ///
  /// In en, this message translates to:
  /// **'Mark as picked up'**
  String get riderActionPickedUp;

  /// Next-step button after pickup
  ///
  /// In en, this message translates to:
  /// **'Mark as on the way'**
  String get riderActionOnTheWay;

  /// Next-step button when on the way
  ///
  /// In en, this message translates to:
  /// **'Mark as delivered'**
  String get riderActionDelivered;

  /// Confirm dialog title for the delivered step
  ///
  /// In en, this message translates to:
  /// **'Delivered?'**
  String get riderDeliveredConfirmTitle;

  /// Confirm dialog body for the delivered step, with the amount to collect
  ///
  /// In en, this message translates to:
  /// **'Only confirm once you handed over the order and took {amount}. This can\'t be undone.'**
  String riderDeliveredConfirmBody(String amount);

  /// Confirm button
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get riderConfirm;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get riderCancel;

  /// The step on screen was out of date
  ///
  /// In en, this message translates to:
  /// **'This order moved on already. Go back and refresh your list.'**
  String get riderStepWrong;

  /// The order was taken off this rider
  ///
  /// In en, this message translates to:
  /// **'This order isn\'t yours any more.'**
  String get riderStepNotYours;

  /// A step call failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save that step. Try again.'**
  String get riderStepFailed;

  /// No description provided for @riderFoodLine.
  ///
  /// In en, this message translates to:
  /// **'Food {amount}'**
  String riderFoodLine(Object amount);

  /// Title of the rider's profile screen
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get riderProfileTitle;

  /// Orders app bar entry to the profile, next to a person icon
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get riderAccountEntry;

  /// Profile section title for the language choice
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get riderLanguageSection;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get riderLanguageArabic;

  /// Language option, written in its own language
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get riderLanguageEnglish;

  /// Profile section title over the ways to reach support
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get riderSectionSupport;

  /// Profile section title over log out and the deletion request
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get riderSectionAccount;

  /// Profile button that dials support
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get riderCallSupport;

  /// Profile button that opens a WhatsApp chat with support
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get riderWhatsapp;

  /// Profile footer button to log out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOut;

  /// Log out confirmation title
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get riderLogOutTitle;

  /// Log out confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get orders'**
  String get riderLogOutBody;

  /// Log out confirmation: primary button, keeps the rider signed in
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get riderLogOutStay;

  /// Log out confirmation: secondary button, signs out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get riderLogOutConfirm;

  /// Shown instead of the log out dialog while the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You have an order in progress. Finish it first.'**
  String get riderLogOutBlocked;

  /// Single button that closes a refusal notice
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get riderOk;

  /// Online pill, rider is online
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get riderOnline;

  /// Online pill, the quiet action at the end of the row: stop taking orders
  ///
  /// In en, this message translates to:
  /// **'Go offline'**
  String get riderGoOffline;

  /// Online pill, rider is offline
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get riderOffline;

  /// Go offline confirmation title
  ///
  /// In en, this message translates to:
  /// **'Go offline?'**
  String get riderOfflineTitle;

  /// Go offline confirmation body
  ///
  /// In en, this message translates to:
  /// **'You won\'t get new orders'**
  String get riderOfflineBody;

  /// Go offline confirmation: primary button, keeps the rider online
  ///
  /// In en, this message translates to:
  /// **'No, stay online'**
  String get riderStayOnline;

  /// Go offline confirmation: secondary button, goes offline
  ///
  /// In en, this message translates to:
  /// **'Yes, take a break'**
  String get riderTakeBreak;

  /// Server refused going offline: the rider has an unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t go offline while you have an unfinished order.'**
  String get riderRefusedActivePart;

  /// Server refused: no rider row, with support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet. Call support.'**
  String get riderRefusedNoRiderRowSupport;

  /// Server refused: no rider row, no support reachable
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t set up as a rider yet.'**
  String get riderRefusedNoRiderRow;

  /// A write did not go through, the screen kept its old state
  ///
  /// In en, this message translates to:
  /// **'Didn\'t change. Try again.'**
  String get riderWriteFailed;

  /// Profile footer button to ask for account deletion
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get riderDeleteRow;

  /// Profile footer, replaces the deletion button once a request is in
  ///
  /// In en, this message translates to:
  /// **'Deletion request sent'**
  String get riderDeleteRowSent;

  /// Title of the deletion request screen
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get riderDeleteTitle;

  /// Deletion screen, first point
  ///
  /// In en, this message translates to:
  /// **'Your request goes to the team. Your account keeps working until they confirm'**
  String get riderDeleteBlockTeam;

  /// Deletion screen, second point
  ///
  /// In en, this message translates to:
  /// **'If you have an order in progress, finish it first'**
  String get riderDeleteBlockOrder;

  /// Deletion screen, third point
  ///
  /// In en, this message translates to:
  /// **'If you have cash from deliveries, hand it in before we close your account'**
  String get riderDeleteBlockCash;

  /// Deletion screen primary button
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get riderDeleteSend;

  /// Deletion screen link that goes back
  ///
  /// In en, this message translates to:
  /// **'No, leave it'**
  String get riderDeleteNo;

  /// Server refused the deletion request: unfinished order
  ///
  /// In en, this message translates to:
  /// **'You can\'t ask to delete your account while you have an unfinished order.'**
  String get riderRefusedDeleteActivePart;

  /// Server refused the deletion request: cash not handed in. Written to fill a gap in the spec
  ///
  /// In en, this message translates to:
  /// **'You have cash from deliveries. Hand it in first.'**
  String get riderRefusedCashUnsettled;

  /// Deletion request recorded, with the rider's phone
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll call you on {phone}.'**
  String riderDeleteSentPhone(String phone);

  /// Deletion request recorded, no phone on the profile
  ///
  /// In en, this message translates to:
  /// **'Request sent. We\'ll be in touch.'**
  String get riderDeleteSentNoPhone;

  /// Profile footer, app version
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String riderVersion(String version);

  /// Profile could not be loaded and there is nothing to show
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account. Try again'**
  String get riderAccountLoadError;

  /// Button that retries a failed load
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderTryAgain;

  /// Extra line when the server says the rider has an unfinished order that the orders list does not show
  ///
  /// In en, this message translates to:
  /// **'One of your orders isn\'t in the list. Call support.'**
  String get riderUnfinishedHidden;

  /// Same line when support cannot be reached from the app
  ///
  /// In en, this message translates to:
  /// **'One of your orders isn\'t in the list.'**
  String get riderUnfinishedHiddenNoSupport;

  /// Pill shown when the online status could not be read; tapping it reads again
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check your status. Tap to try again'**
  String get riderPresenceUnknown;

  /// Row label: the switch that opens the rider app
  ///
  /// In en, this message translates to:
  /// **'Rider mode'**
  String get riderModeLabel;

  /// Row hint: what the switch does
  ///
  /// In en, this message translates to:
  /// **'Open your rider app'**
  String get riderModeHint;

  /// Row on the rider home: open the customer app
  ///
  /// In en, this message translates to:
  /// **'Shop as a customer'**
  String get riderShopAsCustomer;

  /// Orders screen, first tab: the open deliveries
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get riderDoneTabNow;

  /// Orders screen, second tab: the rider's account with the company
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get riderDoneTabDone;

  /// Third tab: the deliveries this rider has finished
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get riderDoneTabHistory;

  /// Bar title over the history tab
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get riderHistoryTitle;

  /// History tab with no finished deliveries
  ///
  /// In en, this message translates to:
  /// **'Nothing finished yet'**
  String get riderHistoryEmpty;

  /// Currency printed small beside the net figure
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get riderDoneCurrency;

  /// Net figure is positive: the rider owes the company
  ///
  /// In en, this message translates to:
  /// **'You owe the company'**
  String get riderDoneSignOwe;

  /// Net figure is negative: the company owes the rider
  ///
  /// In en, this message translates to:
  /// **'The company owes you'**
  String get riderDoneSignOwed;

  /// Net figure is zero
  ///
  /// In en, this message translates to:
  /// **'You\'re square'**
  String get riderDoneSignZero;

  /// Under a negative net figure when support can be called
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get riderDoneNetSupport;

  /// Column on an order's ledger row: the cash he took on that order
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get riderDoneColCollected;

  /// Column on an order's ledger row: the fee less commission, his cut of that order. Ali asked for this word himself (8 Dec 2026), so it is the one allowed use of earned on this screen
  ///
  /// In en, this message translates to:
  /// **'Earned'**
  String get riderDoneColEarned;

  /// Column on an order's ledger row: what the order leaves him owing the company, collected less earned
  ///
  /// In en, this message translates to:
  /// **'Owes'**
  String get riderDoneColOwes;

  /// Ledger row: cash_collected
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get riderDoneRowCollected;

  /// Ledger row: settlement with a negative amount
  ///
  /// In en, this message translates to:
  /// **'Handed in'**
  String get riderDoneRowSettlement;

  /// Ledger row: settlement with a positive amount (0103 admin_payout). The one place the word paid is allowed
  ///
  /// In en, this message translates to:
  /// **'Paid out'**
  String get riderDoneRowPayout;

  /// Ledger row: rider_earning. Never says earned or paid
  ///
  /// In en, this message translates to:
  /// **'Credited'**
  String get riderDoneRowEarning;

  /// Ledger row: an entry type the app does not know
  ///
  /// In en, this message translates to:
  /// **'Other entry'**
  String get riderDoneRowOther;

  /// Button that loads the next page of ledger rows
  ///
  /// In en, this message translates to:
  /// **'See older'**
  String get riderDoneOlder;

  /// Done tab with no ledger rows
  ///
  /// In en, this message translates to:
  /// **'No entries yet'**
  String get riderDoneEmpty;

  /// Done tab could not read the statement
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load. Try again'**
  String get riderDoneError;

  /// Retry button on the Done tab error state
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get riderDoneRetry;

  /// The see older page failed; the button stays
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load older entries.'**
  String get riderDoneMoreFailed;

  /// Row second line: the day and the clock time of the entry
  ///
  /// In en, this message translates to:
  /// **'{day} at {time}'**
  String riderDoneWhen(String day, String time);

  /// The pool of orders waiting for a rider.
  ///
  /// In en, this message translates to:
  /// **'Open orders'**
  String get riderPoolTitle;

  /// How many orders wait in the pool.
  ///
  /// In en, this message translates to:
  /// **'{count} open'**
  String riderPoolOpen(int count);

  /// The pool with nothing in it.
  ///
  /// In en, this message translates to:
  /// **'No orders waiting right now. New ones appear here.'**
  String get riderPoolEmpty;

  /// Button on a pool card; takes every bag in the order.
  ///
  /// In en, this message translates to:
  /// **'Take this order'**
  String get riderPoolClaim;

  /// Pool card line for a bag with nothing to prepare: it has no ready time, so the card says it can be collected now.
  ///
  /// In en, this message translates to:
  /// **'Nothing to prepare, collect it now'**
  String get riderPoolNoPrep;

  /// The claim is in flight.
  ///
  /// In en, this message translates to:
  /// **'Taking it...'**
  String get riderPoolClaiming;

  /// The rider holds as many open orders as rider_max_active_claims allows.
  ///
  /// In en, this message translates to:
  /// **'Finish your current delivery first. You can take another when it is done.'**
  String get riderPoolAtCap;

  /// Someone else claimed it first.
  ///
  /// In en, this message translates to:
  /// **'Another rider took this order.'**
  String get riderPoolTaken;

  /// The pool is closed while offline.
  ///
  /// In en, this message translates to:
  /// **'Go online to see open orders.'**
  String get riderPoolOffline;

  /// A vendor-linked rider is not on the platform pool.
  ///
  /// In en, this message translates to:
  /// **'Your vendor\'s orders come through your vendor, not this list.'**
  String get riderPoolVendorRider;

  /// A claim failed for an unnamed reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t take the order. Try again.'**
  String get riderPoolFailed;

  /// Distance under a kilometre.
  ///
  /// In en, this message translates to:
  /// **'{metres} m away'**
  String riderPoolDistance(int metres);

  /// Distance past a kilometre.
  ///
  /// In en, this message translates to:
  /// **'{km} km away'**
  String riderPoolDistanceKm(String km);

  /// Items in the bag(s).
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String riderPoolItems(int count);

  /// How many shops are left to collect from on one order. One order can hold more than one vendor, and each vendor is one pickup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 pickup} other{{count} pickups}}'**
  String riderJobPickups(int count);

  /// The job card's meta line: how many shops are left, then how long the oldest bag has been ready. One string so the separator is translated with the rest of the line.
  ///
  /// In en, this message translates to:
  /// **'{pickups} · {ago}'**
  String riderJobPickupsAgo(String pickups, String ago);

  /// The cash the rider collects at the door: every waiting bag plus the order's one delivery fee.
  ///
  /// In en, this message translates to:
  /// **'You collect'**
  String get riderPoolCash;

  /// The pool card's collect figure already contains the order's delivery fee, so the rider must not add it
  ///
  /// In en, this message translates to:
  /// **'Includes {amount} delivery fee'**
  String riderPoolFeeIncluded(String amount);

  /// Heading over the rider's notification switch.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get riderNotificationsSection;

  /// The switch that asks the phone for permission and turns pushes off again.
  ///
  /// In en, this message translates to:
  /// **'Order notifications'**
  String get riderNotificationsLabel;

  /// Under the switch, while it is on.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when something new happens on an order you carry'**
  String get riderNotificationsHint;

  /// Under the switch after the phone refused the permission.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off in the phone\'s settings'**
  String get riderNotificationsBlockedHint;

  /// The quiet button under the step, before pickup: hands the order back to the pool (0155).
  ///
  /// In en, this message translates to:
  /// **'Can\'t take it'**
  String get riderDropAction;

  /// Confirm dialog title for handing an order back (0155).
  ///
  /// In en, this message translates to:
  /// **'Hand this order back?'**
  String get riderDropTitle;

  /// Confirm dialog body: what handing back does, and where the pickup line is.
  ///
  /// In en, this message translates to:
  /// **'It goes back to the pool for another rider. Once you have picked the food up you cannot hand it back, so call support instead.'**
  String get riderDropBody;

  /// The filled button in the drop dialog: nothing changes.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get riderDropStay;

  /// The outlined button in the drop dialog: the order leaves this rider.
  ///
  /// In en, this message translates to:
  /// **'Hand it back'**
  String get riderDropConfirm;

  /// Under the step once the order is past pickup: there is no way out but support (0155).
  ///
  /// In en, this message translates to:
  /// **'Call support to hand this order back.'**
  String get riderDropCallSupport;

  /// The first of the three steps under the status pill: the ride to the shop.
  ///
  /// In en, this message translates to:
  /// **'To restaurant'**
  String get riderStepToRestaurant;

  /// The middle step: the food is in the bag.
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get riderStepPickedUp;

  /// The last step: the customer has the food.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get riderStepDelivered;

  /// The swipe under the screen while the bag is at ready: it marks the food collected.
  ///
  /// In en, this message translates to:
  /// **'Swipe to confirm pickup'**
  String get riderSwipePickedUp;

  /// The swipe once the food is collected: it tells the customer the rider is moving.
  ///
  /// In en, this message translates to:
  /// **'Swipe: I\'m on the way'**
  String get riderSwipeOnTheWay;

  /// The swipe on the last step; the confirmation dialog follows it.
  ///
  /// In en, this message translates to:
  /// **'Swipe to confirm delivery'**
  String get riderSwipeDelivered;

  /// Names the flag in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get riderReportAction;

  /// Title of the sheet behind the flag.
  ///
  /// In en, this message translates to:
  /// **'What\'s wrong?'**
  String get riderReportTitle;

  /// Body of the sheet: what choosing a row does.
  ///
  /// In en, this message translates to:
  /// **'Pick what happened and we\'ll send it to support with the order.'**
  String get riderReportBody;

  /// Names the support button in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get riderHelpAction;

  /// Names the back arrow in the app bar, on a long press and for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get riderBackAction;
}

class _RiderLocalizationsDelegate
    extends LocalizationsDelegate<RiderLocalizations> {
  const _RiderLocalizationsDelegate();

  @override
  Future<RiderLocalizations> load(Locale locale) {
    return SynchronousFuture<RiderLocalizations>(
      lookupRiderLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_RiderLocalizationsDelegate old) => false;
}

RiderLocalizations lookupRiderLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return RiderLocalizationsAr();
    case 'en':
      return RiderLocalizationsEn();
  }

  throw FlutterError(
    'RiderLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
